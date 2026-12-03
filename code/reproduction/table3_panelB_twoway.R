cmd_args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", cmd_args[grepl("^--file=", cmd_args)][1])
REPO <- Sys.getenv("EVENTDB_REPO", unset = normalizePath(file.path(dirname(normalizePath(file_arg)), "..", "..")))
suppressPackageStartupMessages({library(fixest); library(data.table)})
OUT <- file.path(REPO, "outputs", "reproduction")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
CONTROLS <- c("ln_GDP_product", "ln_ER", "FTA_Dummy")
CUT <- as.Date("2019-03-01")
PF <- readRDS(file.path(REPO, "data/analysis/prep_panel_fair.rds"))
PD <- PF$pd
u_wide <- dcast(PD[, .(ISO, YearMonth, db, u_Agg)], ISO + YearMonth ~ db, value.var = "u_Agg")
W <- merge(PD[db == "GDELT", .(ISO, Country, YearMonth, Trade_Total, Trade_Imports, Trade_Exports,
                               ln_GDP_product, ln_ER, FTA_Dummy)], u_wide, by = c("ISO", "YearMonth"))
TS_ISO <- unique(PD[db == "Tsinghua" & !is.na(Pol_Agg), ISO])
W[, ts_cov := ISO %in% TS_ISO]
W <- W[YearMonth <= CUT]

fit_one <- function(d, outcome, target, family) {
  shocks <- if (family == "3db") c("GDELT", "ICEWS", "Phoenix") else c("GDELT", "ICEWS", "Phoenix", "Tsinghua")
  need <- c(outcome, shocks, CONTROLS)
  d <- d[complete.cases(d[, ..need])]
  form <- as.formula(sprintf("%s ~ %s | ISO + YearMonth", outcome, paste(c(shocks, CONTROLS), collapse = " + ")))
  fit <- fepois(form, data = d, cluster = ~ISO + YearMonth, glm.iter = 100)
  ct <- coeftable(fit)
  data.table(family = family, outcome = outcome, database = sub("^u_Agg_", "", target),
             beta = ct[target, "Estimate"], se = ct[target, "Std. Error"], p = ct[target, "Pr(>|z|)"],
             n = nobs(fit), countries = uniqueN(d$ISO), clusters = "ISO + YearMonth")
}
rows <- list()
for (family in c("3db", "4db")) {
  d <- if (family == "3db") W else W[ts_cov == TRUE]
  shocks <- if (family == "3db") c("GDELT", "ICEWS", "Phoenix") else c("GDELT", "ICEWS", "Phoenix", "Tsinghua")
  for (outcome in c("Trade_Imports", "Trade_Exports")) {
    for (target in shocks) rows[[length(rows) + 1]] <- fit_one(d, outcome, target, family)
  }
}
res <- rbindlist(rows)
stopifnot(nrow(res) == 14)
fwrite(res, file.path(OUT, "table3_panelB_twoway.csv"))
print(res)
