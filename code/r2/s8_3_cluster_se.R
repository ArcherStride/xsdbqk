## ============================================================================
## s8_3_cluster_se.R -- Table S8-3, country-clustered and two-way-clustered SEs
##                      (Reviewer 2, minor 1; Table S8-3 is the PPML aggregation
##                      sensitivity table).
##
## Re-estimates the ten aggregation variants exactly as published (quasi-Poisson
## PPML with country and year-month fixed effects, duplicates removed by
## Country-month) and adds three variance estimators:
##   - conventional quasi-Poisson (as published),
##   - country-clustered (normal and t with G-1 df),
##   - two-way country + year-month clustered (t with G-1 df).
##
## Inputs : <data>/panel/panel_clean.csv
##          <data>/panel/s8/shift_indices.rds
##          <data>/panel/s8/form_indices.rds
## Outputs: s8_3_cluster_se_all.csv    (10 variants x dedup TRUE/FALSE)
##          s8_3_cluster_se_final.csv  (dedup = TRUE, the published specification)
##          run_log.txt
##
## Run: Rscript code/r2/s8_3_cluster_se.R [--data D] [--out O]
## ============================================================================

HERE <- (function() {
  cmd <- commandArgs(trailingOnly = FALSE)
  f <- sub("^--file=", "", cmd[grepl("^--file=", cmd)][1])
  if (length(f) == 0 || is.na(f)) normalizePath(getwd()) else dirname(normalizePath(f))
})()
source(file.path(HERE, "00_paths.R"))
ARGS <- r2_args()
r2_need_pkgs(c("fixest", "data.table"))
suppressPackageStartupMessages({library(fixest); library(data.table)})

DATA <- r2_data_dir(ARGS, required = "panel/panel_clean.csv")
OUT  <- r2_out_dir(ARGS)
RDS  <- file.path(DATA, "panel", "s8")

LOG <- character()
say <- function(...) {
  line <- paste0(...)
  LOG <<- c(LOG, line)
  cat(line, "\n")
}
say("== s8_3_cluster_se.R ===================================================")
for (l in r2_session_lines(DATA, c(file.path(DATA, "panel", "panel_clean.csv"),
                                   file.path(RDS, "shift_indices.rds"),
                                   file.path(RDS, "form_indices.rds")))) say(l)

sh <- as.data.table(readRDS(file.path(RDS, "shift_indices.rds")))
fo <- as.data.table(readRDS(file.path(RDS, "form_indices.rds")))
panel <- fread(file.path(DATA, "panel", "panel_clean.csv"))
setnames(panel, sub("^\ufeff", "", names(panel)))
panel[, month := as.Date(month)]

gd <- rbind(sh, fo)[DB == "GDELT", .(Country, month, Score = Index_Value, label)]
labels <- sort(unique(gd[["label"]]))

res <- list()
for (lb in labels) {
  df <- gd[label == lb]
  for (dedup in c(FALSE, TRUE)) {
    dd <- if (dedup) unique(df, by = c("Country", "month")) else df
    m  <- merge(panel, dd, by = c("Country", "month"), all = FALSE)[!is.na(Score) & !is.na(Trade_Total)]
    if (nrow(m) < 200) next
    fit <- feglm(Trade_Total ~ Score + ln_GDP_product + ln_ER + FTA_Dummy | Country + month,
                 data = m, family = quasipoisson)
    cf <- as.numeric(coef(fit)["Score"])
    se_def <- as.numeric(se(fit)["Score"])                       # as published
    se_c   <- tryCatch(as.numeric(se(fit, vcov = ~Country)["Score"]), error = function(e) NA_real_)
    se_cm  <- tryCatch(as.numeric(se(fit, vcov = ~Country + month)["Score"]), error = function(e) NA_real_)
    p_c    <- tryCatch(as.numeric(pvalue(fit, vcov = ~Country)["Score"]), error = function(e) NA_real_)
    p_cm   <- tryCatch(as.numeric(pvalue(fit, vcov = ~Country + month)["Score"]), error = function(e) NA_real_)
    res[[length(res) + 1]] <- data.table(
      Variant = lb, Deduplicated = dedup, Coefficient = cf,
      SE_published = se_def, P_published = 2 * pnorm(-abs(cf / se_def)),
      SE_country = se_c, P_country_t = p_c,
      SE_twoway = se_cm, P_twoway = p_cm,
      N = nrow(m), Countries = uniqueN(m$Country),
      DefaultVcovFixest = paste(attr(se(fit), "type"), collapse = "/")
    )
  }
}
R <- rbindlist(res, fill = TRUE)
fwrite(R, file.path(OUT, "s8_3_cluster_se_all.csv"))

F <- R[Deduplicated == TRUE]
fwrite(F, file.path(OUT, "s8_3_cluster_se_final.csv"))

say("")
say(sprintf("published-reproduction rows (dedup = TRUE): %d variants; N = %s; countries = %s",
            nrow(F), paste(unique(F$N), collapse = ","), paste(unique(F$Countries), collapse = ",")))
print(F[, .(Variant, Coefficient, SE_published, P_published, SE_country, P_country_t,
            SE_twoway, P_twoway)], digits = 5)
say("")
say("sign/ratio summary (country-clustered vs published SE):")
print(F[, .(Variant, ratio = SE_country / SE_published, p_t = P_country_t)], digits = 4)
say("")
say(sprintf("variants with p < 0.05: conventional %d/%d | country (t) %d/%d | two-way (t) %d/%d",
            sum(F$P_published < 0.05), nrow(F),
            sum(F$P_country_t < 0.05, na.rm = TRUE), nrow(F),
            sum(F$P_twoway < 0.05, na.rm = TRUE), nrow(F)))
say(sprintf("country-clustered SE / published SE ratio: %.3f .. %.3f",
            min(F$SE_country / F$SE_published), max(F$SE_country / F$SE_published)))
say("DONE s8_3_cluster_se.R")
r2_write_lines(LOG, file.path(OUT, "run_log.txt"))
