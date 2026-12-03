cmd_args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", cmd_args[grepl("^--file=", cmd_args)][1])
REPO <- Sys.getenv("EVENTDB_REPO", unset = normalizePath(file.path(dirname(normalizePath(file_arg)), "..", "..")))
suppressPackageStartupMessages({library(fixest); library(data.table)})
OUT <- file.path(REPO, "outputs", "reproduction")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
GH <- REPO
CONTROLS <- c("ln_GDP_product", "ln_ER", "FTA_Dummy")
CUT <- as.Date("2019-03-01")
set.seed(20261115)
B <- 999

PF <- readRDS(file.path(GH, "data/analysis/prep_panel_fair.rds")); PD <- PF$pd
u_wide <- dcast(PD[, .(ISO, YearMonth, db, u_Agg, u_CHN_Partner, u_Partner_CHN)],
                ISO + YearMonth ~ db, value.var = c("u_Agg", "u_CHN_Partner", "u_Partner_CHN"))
W <- merge(PD[db == "GDELT", .(ISO, Country, YearMonth, Trade_Total, Trade_Exports, Trade_Imports,
                               ln_GDP_product, ln_ER, FTA_Dummy)], u_wide, by = c("ISO", "YearMonth"))
TS_ISO <- unique(PD[db == "Tsinghua" & !is.na(Pol_Agg), ISO])
W[, ts_cov := ISO %in% TS_ISO]
G <- PD[db == "GDELT"]

# ---- 共同窗口内的重算冲击（口径 C），用于 M7/M8 ----
mkz <- function(x){mu<-mean(x,na.rm=TRUE);sg<-sd(x,na.rm=TRUE);if(is.na(sg)||sg==0)rep(NA_real_,length(x)) else (x-mu)/sg}
ar1f <- function(x) { if (sum(!is.na(x)) < 12) return(rep(NA_real_, length(x)))
  fit <- tryCatch(arima(x, order=c(1,0,0), include.mean=TRUE), error=function(e) NULL)
  if (is.null(fit)) rep(NA_real_, length(x)) else as.vector(residuals(fit)) }
Gc <- copy(G)[YearMonth <= CUT]
Gc[, PolZc := mkz(Pol_Agg), by = ISO]
Gc[, uc_Agg := ar1f(PolZc), by = ISO]
Gc[, PolZc_imp := mkz(Pol_Partner_CHN), by = ISO]
Gc[, uc_imp := ar1f(PolZc_imp), by = ISO]

# ---- 设计矩阵构造：冲击在首位 ----
make_X <- function(d, shocks, target) {
  rhs <- paste(c(shocks, CONTROLS, "factor(ISO)", "factor(YearMonth)"), collapse = " + ")
  X <- model.matrix(as.formula(paste("~", rhs)), data = d)
  # 处理可能的秩亏（用 qr 去掉别名列）
  qrX <- qr(X)
  if (qrX$rank < ncol(X)) {
    keep <- sort(qrX$pivot[1:qrX$rank])
    X <- X[, keep, drop = FALSE]
  }
  # 把目标冲击列移到第 1 列
  jt <- which(colnames(X) == target)
  if (length(jt) != 1) stop("target column not found: ", target)
  X <- X[, c(jt, setdiff(seq_len(ncol(X)), jt)), drop = FALSE]
  X
}

run_wcb <- function(d, y, shocks, target, label, note = "") {
  need <- c(y, shocks, CONTROLS)
  d <- d[complete.cases(d[, ..need])]
  setorder(d, ISO, YearMonth)
  d[, ISO := factor(ISO)]
  # 无约束
  fml_u <- as.formula(sprintf("%s ~ %s + %s | ISO + YearMonth", y,
                              paste(shocks, collapse = " + "), paste(CONTROLS, collapse = " + ")))
  fit_u <- fepois(fml_u, data = d, cluster = ~ISO, glm.iter = 100)
  ct <- coeftable(fit_u)
  bhat <- ct[target, "Estimate"]; se_fix <- ct[target, "Std. Error"]; p_fix <- ct[target, "Pr(>|z|)"]
  # 约束（去掉目标冲击）
  other <- setdiff(shocks, target)
  rhs_r <- paste(c(other, CONTROLS), collapse = " + ")
  fml_r <- as.formula(sprintf("%s ~ %s | ISO + YearMonth", y, rhs_r))
  fit_r <- fepois(fml_r, data = d, cluster = ~ISO, glm.iter = 100)
  mu0 <- fitted(fit_r)
  yv <- d[[y]]
  u0 <- yv - mu0
  X <- make_X(d, shocks, target)
  # 秩核对
  sv <- svd(X, nu = 0, nv = 0)$d
  cat(sprintf("  [%s] n=%d p=%d rank_ok=%s cond=%.1e\n", label, nrow(d), ncol(X),
              diff(range(sv)) < 1e12, max(sv) / min(sv)))
  Wm <- sqrt(pmu <- pmax(mu0, 1e-8))
  A <- crossprod(X * Wm)
  e1 <- numeric(ncol(X)); e1[1] <- 1
  b1 <- tryCatch(solve(A, e1), error = function(e) qr.solve(A, e1))
  # 国家分数
  gvec <- as.integer(d$ISO)
  Sg <- rowsum(X * u0, group = gvec)
  s_g <- as.vector(Sg %*% b1)
  se0 <- sqrt(sum(s_g^2))
  t_obs <- bhat / se0
  t_obs_fix <- bhat / se_fix
  # 999 Rademacher
  Gg <- length(s_g)
  tstar <- numeric(B)
  for (b in 1:B) {
    w <- sample(c(-1, 1), Gg, replace = TRUE)
    tstar[b] <- sum(w * s_g) / se0
  }
  p_sym <- mean(abs(tstar) >= abs(t_obs))
  p_sym_fix <- mean(abs(tstar) >= abs(t_obs_fix))
  q95_abs_t <- as.numeric(quantile(abs(tstar), 0.95))
  ci_lo <- bhat - q95_abs_t * se0; ci_hi <- bhat + q95_abs_t * se0
  cat(sprintf("  [%s] beta=%.5f se_fix=%.5f se0=%.5f ratio=%.3f p_fix=%.4f  p_wcb=%.4f CI=[%.5f,%.5f]\n",
              label, bhat, se_fix, se0, se_fix / se0, p_fix, p_sym, ci_lo, ci_hi))
  list(summary = data.table(model = label, y = y, shocks = paste(shocks, collapse = "|"),
                            target = target, bhat = bhat, se_country_fixest = se_fix,
                            se_score = se0, se_ratio = se_fix / se0, t_obs = t_obs,
                            p_fixest = p_fix, p_wcb_sym = p_sym, p_wcb_sym_fixdenom = p_sym_fix,
                            q95_abs_t = q95_abs_t, ci_lo = ci_lo, ci_hi = ci_hi, n = nrow(d),
                            n_clusters = Gg, B = B, note = note),
       draws = data.table(model = label, tstar = tstar))
}

models <- list(
  list(d = G, y = "Trade_Total", shocks = "u_Agg", target = "u_Agg",
       label = "M1_GDELT_total_full", note = "S11-1 baseline"),
  list(d = G, y = "Trade_Imports", shocks = "u_Partner_CHN", target = "u_Partner_CHN",
       label = "M2_GDELT_import_dir_full", note = "S11-2a GD-Import->Imports h=0"),
  list(d = G, y = "Trade_Imports", shocks = "u_Agg", target = "u_Agg",
       label = "M3_GDELT_import_agg_full", note = "S11-2a GD-Total->Imports h=0"),
  list(d = W[YearMonth <= CUT], y = "Trade_Imports",
       shocks = c("u_Agg_GDELT","u_Agg_ICEWS","u_Agg_Phoenix"), target = "u_Agg_GDELT",
       label = "M4_horse3_import_GDELT", note = "Table 3 3db 25c"),
  list(d = W[YearMonth <= CUT & ts_cov == TRUE], y = "Trade_Exports",
       shocks = c("u_Agg_GDELT","u_Agg_ICEWS","u_Agg_Phoenix","u_Agg_Tsinghua"),
       target = "u_Agg_Phoenix", label = "M5_horse4_export_Phoenix", note = "Table 3 4db 11c"),
  list(d = W[YearMonth <= CUT], y = "Trade_Exports",
       shocks = c("u_Agg_GDELT","u_Agg_ICEWS","u_Agg_Phoenix"), target = "u_Agg_Phoenix",
       label = "M6_horse3_export_Phoenix", note = "Table 3 3db 25c"),
  list(d = Gc, y = "Trade_Total", shocks = "uc_Agg", target = "uc_Agg",
       label = "M7_GDELT_total_common_C", note = "N1 common window, re-z shock"),
  list(d = Gc, y = "Trade_Imports", shocks = "uc_imp", target = "uc_imp",
       label = "M8_GDELT_import_dir_common_C", note = "N1 common window, directional re-z shock")
)

out <- list(); draws <- list()
for (m in models) {
  cat("\n==", m$label, "==\n")
  r <- tryCatch(run_wcb(m$d, m$y, m$shocks, m$target, m$label, m$note), error = function(e) {
    cat("  ERROR:", conditionMessage(e), "\n"); NULL })
  if (!is.null(r)) { out[[length(out)+1]] <- r$summary; draws[[length(draws)+1]] <- r$draws }
}
S <- rbindlist(out); D <- rbindlist(draws)
fwrite(S, file.path(OUT, "N4_wcb.csv"))
fwrite(D, file.path(OUT, "N4_wcb_draws.csv"))
cat("\n=== N4 summary ===\n"); print(S)
cat("\nDONE N4\n")
