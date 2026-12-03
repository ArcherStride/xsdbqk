suppressPackageStartupMessages({library(fixest); library(data.table)})
ROOT <- getwd()
PD <- as.data.frame(readRDS(file.path(ROOT, "data", "analysis", "prep_panel_fair.rds"))$pd)
u <- PD[, c("ISO", "YearMonth", "db", "u_Agg")]
u_wide <- reshape(u, direction = "wide", idvar = c("ISO", "YearMonth"), timevar = "db")
names(u_wide) <- sub("^u_Agg\\.", "u_Agg_", names(u_wide))
g <- PD[PD$db == "GDELT", c("ISO", "Country", "YearMonth", "Trade_Total", "Trade_Exports", "Trade_Imports", "ln_GDP_product", "ln_ER", "FTA_Dummy")]
W <- merge(g, u_wide, by = c("ISO", "YearMonth"))
TS_ISO <- unique(PD$ISO[PD$db == "Tsinghua" & !is.na(PD$Pol_Agg)])
mk_vif <- function(d, vars, within = TRUE) {
    dd <- as.data.frame(d[complete.cases(d[, vars, drop = FALSE]), ])
    use <- vars
    if (within) {
        for (v in vars) dd[[paste0(v, "_r")]] <- as.numeric(resid(feols(as.formula(sprintf("%s ~ 1 | ISO + YearMonth", v)), data = dd)))
        use <- paste0(vars, "_r")
    }
    x <- as.matrix(dd[, use, drop = FALSE])
    rbindlist(lapply(seq_along(vars), function(j) {
        r2 <- summary(lm(x[, j] ~ x[, -j, drop = FALSE]))$r.squared
        data.table(Term = vars[j], VIF = 1 / (1 - r2), N = nrow(dd))
    }))
}
result <- rbindlist(list(
    mk_vif(W, c("u_Agg_GDELT", "u_Agg_ICEWS", "u_Agg_Phoenix"))[, Specification := "3db_25c_total_cap201903"],
    mk_vif(W[W$ISO %in% TS_ISO, ], c("u_Agg_GDELT", "u_Agg_ICEWS", "u_Agg_Phoenix", "u_Agg_Tsinghua"))[, Specification := "4db_11c_total_cap201903"]
))
result[, `:=`(N_countries = ifelse(Specification == "3db_25c_total_cap201903", 25L, 11L), Within_FE_residualised = TRUE)]
setcolorder(result, c("Specification", "Term", "VIF", "N", "N_countries", "Within_FE_residualised"))
print(result)
out <- file.path(ROOT, "outputs", "current")
dir.create(out, recursive = TRUE, showWarnings = FALSE)
fwrite(result, file.path(out, "Table_S22_trade_vif.csv"))
