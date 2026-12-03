cmd_args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", cmd_args[grepl("^--file=", cmd_args)][1])
REPO <- Sys.getenv("EVENTDB_REPO", unset = normalizePath(file.path(dirname(normalizePath(file_arg)), "..", "..")))
suppressPackageStartupMessages({library(fixest); library(data.table)})
OUT <- file.path(REPO, "outputs", "reproduction")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
GH <- REPO
DATA_DIR <- file.path(REPO, "data", "analysis", "s17")
CONTROLS <- c("ln_GDP_product", "ln_ER", "FTA_Dummy")
panel <- fread(file.path(REPO, "data", "analysis", "panel_clean.csv"),
               encoding = "UTF-8")
setnames(panel, sub("^\ufeff", "", names(panel)))
panel[, YearMonth := as.Date(month)]

idx <- fread(file.path(DATA_DIR, "13_gdelt_monthly_index.csv"), encoding = "UTF-8")
setnames(idx, c("index_geo_x", "index_geo_y"), c("index_geo_raw", "index_geo_dedup"), skip_absent = TRUE)
idx[, year := ym %/% 100][, mon := ym %% 100]
idx[, YearMonth := as.Date(sprintf("%04d-%02d-01", year, mon))]
idx[, Country := P]
# 文章数加权指数：log 事件量
idx[, ln_n := log(n)][, ln_n_ded := log(n_ded)]

# 已发布分数（基线 V0）
pub <- fread(file.path(REPO, "data", "monthly", "gdelt_scores.csv"),
             encoding = "UTF-8")
pub <- pub[Index_Type == "Aggregated", .(Country = Partner, YearMonth = as.Date(paste0(YearMonth, "-01")),
                                         Pol_Agg_pub = Index_Value)]

D <- merge(idx[, .(Country, YearMonth, index_geo_raw, index_geo_dedup, index_artw, n, n_ded, dup_share, ln_n, ln_n_ded)],
           pub, by = c("Country", "YearMonth"), all.x = TRUE)
D <- merge(D, panel[, .(ISO, Country, YearMonth, Trade_Total, ln_GDP_product, ln_ER, FTA_Dummy)],
           by = c("Country", "YearMonth"), all.y = TRUE)
setorder(D, Country, YearMonth)

mkz <- function(x){mu<-mean(x,na.rm=TRUE);sg<-sd(x,na.rm=TRUE);if(is.na(sg)||sg==0)rep(NA_real_,length(x)) else (x-mu)/sg}
ar1 <- function(x){ if (sum(!is.na(x)) < 12) return(rep(NA_real_,length(x)))
  fit <- tryCatch(arima(x, order=c(1,0,0), include.mean=TRUE), error=function(e) NULL)
  if (is.null(fit)) rep(NA_real_,length(x)) else as.vector(residuals(fit)) }

mk_shock <- function(var) { D[, zz := mkz(get(var)), by = ISO]; D[, uu := ar1(zz), by = ISO]; D$uu }
D[, u_pub := mk_shock("Pol_Agg_pub")]
D[, u_raw := mk_shock("index_geo_raw")]
D[, u_ded := mk_shock("index_geo_dedup")]
D[, u_art := mk_shock("index_artw")]

corrs <- data.table(
  pair = c("released vs reconstructed_raw", "reconstructed_raw vs dedup", "released vs artweighted"),
  rho = c(cor(D$Pol_Agg_pub, D$index_geo_raw, use = "complete.obs"),
          cor(D$index_geo_raw, D$index_geo_dedup, use = "complete.obs"),
          cor(D$Pol_Agg_pub, D$index_artw, use = "complete.obs")),
  rho_shock = c(cor(D$u_pub, D$u_raw, use = "complete.obs"),
                cor(D$u_raw, D$u_ded, use = "complete.obs"),
                cor(D$u_pub, D$u_art, use = "complete.obs")))
# 相关系数的 n
corrs[, n := nrow(D)]

run <- function(dat, extra = character(0), shock = "u_pub", label) {
  dat <- copy(dat)
  rhs <- c(shock, extra, CONTROLS)
  dd <- dat[complete.cases(dat[, ..rhs])]
  f <- as.formula(sprintf("Trade_Total ~ %s | ISO + YearMonth", paste(rhs, collapse = " + ")))
  fit <- fepois(f, data = dd, cluster = ~ISO, glm.iter = 100)
  ct <- coeftable(fit)
  data.table(variant = label, est = ct[shock, "Estimate"], se = ct[shock, "Std. Error"],
             p = ct[shock, "Pr(>|z|)"], n = nrow(dd), nclust = uniqueN(dd$ISO),
             extra = paste(extra, collapse = "+"), shock = shock)
}
R <- rbindlist(list(
  run(D, character(0), "u_pub", "V0_released_baseline"),
  run(D, character(0), "u_raw", "V1_reconstructed_raw"),
  run(D, character(0), "u_ded", "V2_dedup_index"),
  run(D, character(0), "u_art", "V3_article_weighted_index"),
  run(D, "ln_n", "u_pub", "V4_released_plus_log_volume"),
  run(D, "ln_n_ded", "u_ded", "V5_dedup_plus_log_volume"),
  run(D, "ln_n", "u_pub", "V6_released_plus_volume_only_check")
))
# V4/V6 只差 shock，相同；保留一条即可
R <- R[variant != "V6_released_plus_volume_only_check"]
fwrite(R, file.path(OUT, "N6_dedup_volume.csv"))
fwrite(corrs, file.path(OUT, "N6_index_correlations.csv"))
cat("\n=== N6 ===\n"); print(R)
cat("\n=== index correlations ===\n"); print(corrs)

# 事件量增长摘要
vol <- fread(file.path(DATA_DIR, "13_gdelt_monthly_volume.csv"), encoding = "UTF-8")
vol[, year := ym %/% 100]
yr <- vol[, .(events = sum(n), events_ded = sum(n_ded), dup = 1 - sum(n_ded) / sum(n)), by = year]
first5 <- yr[year %in% 2002:2006, mean(events)]
last5 <- yr[year %in% 2021:2025, mean(events)]
summ <- data.table(
  item = c("annual_events_mean_2002_2006", "annual_events_mean_2021_2025", "growth_multiple",
           "dup_share_2002_2006", "dup_share_2021_2025", "dup_share_overall",
           "months_in_index", "partners_in_index"),
  value = c(first5, last5, last5 / first5,
            yr[year %in% 2002:2006, mean(dup)], yr[year %in% 2021:2025, mean(dup)],
            vol[, 1 - sum(n_ded) / sum(n)], nrow(vol), length(unique(idx$Country))))
fwrite(summ, file.path(OUT, "N6_volume_growth.csv"))
cat("\n=== volume growth ===\n"); print(summ)
cat("\nDONE N6\n")
