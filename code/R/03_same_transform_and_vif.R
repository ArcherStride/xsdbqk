suppressPackageStartupMessages({
    library(fixest)
    library(data.table)
})
ROOT <- getwd()
OUT <- file.path(ROOT, "outputs", "current")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
CONTROLS <- c("ln_GDP_product", "ln_ER", "FTA_Dummy")
FLOWS <- c("Trade_Total", "Trade_Imports", "Trade_Exports")
CUT <- as.Date("2019-03-01")

panel <- fread(file.path(ROOT, "data", "analysis", "panel_clean.csv"), encoding = "UTF-8")
setnames(panel, sub("^\ufeff", "", names(panel)))
panel[, YearMonth := as.Date(month)]
panel <- panel[YearMonth <= CUT]
read_monthly <- function(db) {
    path <- file.path(ROOT, "data", "monthly", paste0(tolower(db), "_scores.csv"))
    dt <- fread(path, encoding = "UTF-8")
    if (db == "Tsinghua") {
        dt <- dt[, .(Country, YearMonth, Score)]
    } else {
        dt <- dt[Index_Type == "Aggregated", .(Country = Partner, YearMonth, Score = Index_Value)]
    }
    dt[, YearMonth := as.Date(paste0(YearMonth, "-01"))]
    dt[, db := db]
    dt <- dt[YearMonth <= CUT]
    dt
}
scores <- rbindlist(lapply(c("GDELT", "ICEWS", "Phoenix", "Tsinghua"), read_monthly))
pd <- merge(panel, scores, by = c("Country", "YearMonth"), all.x = TRUE)
cat("QA input rows: panel=", nrow(panel), " scores=", nrow(scores), " merged=", nrow(pd), "\n")
print(table(pd$db, useNA = "ifany"))
for (check_db in c("GDELT", "ICEWS", "Phoenix", "Tsinghua")) {
    check_subset <- pd[which(pd$db == check_db), ]
    cat("QA subset:", check_db, "rows=", nrow(check_subset), "countries=", uniqueN(check_subset$ISO), "\n")
}
setorder(pd, db, ISO, YearMonth)
z <- function(x) {
    if (all(is.na(x)) || sd(x, na.rm = TRUE) == 0) return(rep(NA_real_, length(x)))
    (x - mean(x, na.rm = TRUE)) / sd(x, na.rm = TRUE)
}
ar1 <- function(x) {
    if (sum(!is.na(x)) < 12) return(rep(NA_real_, length(x)))
    fit <- tryCatch(arima(x, order = c(1, 0, 0), include.mean = TRUE), error = function(e) NULL)
    if (is.null(fit)) rep(NA_real_, length(x)) else as.vector(residuals(fit))
}
pd[, level_z := z(Score), by = .(db, ISO)]
pd[, pol_z := z(Score), by = .(db, ISO)]
pd[, d_score := Score - shift(Score), by = .(db, ISO)]
pd[db == "Tsinghua", pol_z := z(d_score), by = ISO]
pd[, u := ar1(pol_z), by = .(db, ISO)]
pd[db == "Tsinghua", u := pol_z]

fit_row <- function(d, outcome, terms, cluster, label, transform) {
    need <- c(outcome, terms, CONTROLS)
    d <- d[complete.cases(d[, ..need])]
    form <- as.formula(sprintf("%s ~ %s | ISO + YearMonth", outcome, paste(c(terms, CONTROLS), collapse = " + ")))
    fit <- fepois(form, data = d, cluster = as.formula(cluster), glm.iter = 100)
    cat("QA fit:", label, "db=", paste(unique(d$db), collapse = ","), "rows=", nrow(d), "nobs=", nobs(fit), "\n")
    ct <- coeftable(fit)
    rbindlist(lapply(terms, function(term) {
        data.table(analysis = label, Database = if (startsWith(label, "Single-database")) as.character(d$db[1]) else term, Outcome = outcome,
                   Coefficient = ct[term, "Estimate"], SE = ct[term, "Std. Error"],
                   P_value = ct[term, "Pr(>|z|)"], N = nobs(fit),
                   N_countries = uniqueN(d$ISO), Window = "2002-01 to 2019-03",
                   Transformation = transform, Cluster = cluster)
    }))
}
rows <- list()
for (db_loop in c("GDELT", "ICEWS", "Phoenix", "Tsinghua")) {
    single_data <- pd[which(pd$db == db_loop), ]
    if (length(unique(single_data$db)) != 1 || unique(single_data$db) != db_loop) stop("Single-database subset failed")
    cat("QA eager single:", db_loop, "rows=", nrow(single_data), "\n")
    for (flow in FLOWS) {
        rows[[length(rows) + 1]] <- fit_row(single_data, flow, "level_z", "~ISO", "Single-database common level-z", "Within-country, within-window level-z for every database; no AR(1) or first difference")
    }
}
level_wide <- dcast(pd[, .(ISO, Country, YearMonth, db, level_z)], ISO + Country + YearMonth ~ db, value.var = "level_z")
base <- merge(panel[, .(ISO, Country, YearMonth, Trade_Total, Trade_Imports, Trade_Exports, ln_GDP_product, ln_ER, FTA_Dummy)], level_wide, by = c("ISO", "YearMonth"), all.x = TRUE)
ts_iso <- unique(pd[db == "Tsinghua" & !is.na(Score), ISO])
for (flow in FLOWS) {
    rows[[length(rows) + 1]] <- fit_row(base, flow, c("GDELT", "ICEWS", "Phoenix"), "~ISO + YearMonth", "Horse race 3-db common level-z", "Within-country, within-window level-z for every database; no AR(1) or first difference")
    rows[[length(rows) + 1]] <- fit_row(base[ISO %in% ts_iso], flow, c("GDELT", "ICEWS", "Phoenix", "Tsinghua"), "~ISO + YearMonth", "Horse race 4-db common level-z", "Within-country, within-window level-z for every database; no AR(1) or first difference")
}
s21 <- rbindlist(rows)
if (nrow(s21) != 33) stop("Expected 33 common-transformation rows (12 single + 9 three-db + 12 four-db), found ", nrow(s21))
fwrite(s21, file.path(OUT, "Table_S21_same_transformation.csv"))

u_wide <- dcast(pd[, .(ISO, Country, YearMonth, db, u)], ISO + Country + YearMonth ~ db, value.var = "u")
w <- merge(panel[, .(ISO, Country, YearMonth, Trade_Total, Trade_Imports, Trade_Exports, ln_GDP_product, ln_ER, FTA_Dummy)], u_wide, by = c("ISO", "YearMonth"), all.x = TRUE)
vif_compute <- function(d, vars, spec, within) {
    dd <- as.data.frame(d[complete.cases(d[, ..vars])])
    use <- vars
    if (within) {
        for (v in vars) dd[[paste0(v, "_r")]] <- as.numeric(resid(feols(as.formula(sprintf("%s ~ 1 | ISO + YearMonth", v)), data = dd)))
        use <- paste0(vars, "_r")
    }
    x <- as.matrix(dd[, use, drop = FALSE])
    rbindlist(lapply(seq_along(vars), function(j) {
        r2 <- summary(lm(x[, j] ~ x[, -j, drop = FALSE]))$r.squared
        data.table(Specification = spec, Term = vars[j], VIF = 1 / (1 - r2), N = nrow(dd), Within_FE_residualised = within)
    }))
}
vrows <- list(
    vif_compute(w, c("GDELT", "ICEWS", "Phoenix"), "3db_25c_total_cap201903", TRUE),
    vif_compute(w[ISO %in% ts_iso], c("GDELT", "ICEWS", "Phoenix", "Tsinghua"), "4db_11c_total_cap201903", TRUE),
    vif_compute(w, c("GDELT", "ICEWS", "Phoenix"), "3db_25c_total_raw", FALSE)
)
s22 <- rbindlist(vrows)
diag <- file.path(ROOT, "outputs", "diagnostics")
dir.create(diag, recursive = TRUE, showWarnings = FALSE)
fwrite(s22, file.path(diag, "vif_from_monthly.csv"))
writeLines(capture.output(sessionInfo()), file.path(OUT, "same_transform_session.txt"))
cat("S21 rows:", nrow(s21), "S22 rows:", nrow(s22), "\n")
print(s21[, .(analysis, Database, Outcome, Coefficient, P_value, N, N_countries)])
print(s22)
