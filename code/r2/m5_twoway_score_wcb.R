## ============================================================================
## m5_twoway_score_wcb.R -- two-way (country x year-month) score wild cluster
## bootstrap for the 21 coefficients of Table 3 Panel B (Table S15d).
##
## Estimator: PPML (fixest::fepois), common window 2002-01 .. 2019-03,
##   y ~ shocks + ln_GDP_product + ln_ER + FTA_Dummy | ISO + YearMonth
## Reported inference: two-way cluster-robust (ISO + YearMonth).
##
## Bootstrap design (validated version, method = "mnv"), following the multiway
## wild cluster bootstrap of MacKinnon, Nielsen and Webb (2017, 2023; implemented
## in Stata boottest, Roodman et al. 2019):
##   the multipliers are applied at the dimension with the fewest clusters (here
##   country: G = 25 or 11, against T = 206/207 months) and the bootstrap t
##   statistic is studentised by the two-way score variance recomputed in each
##   draw.  With w_g iid Rademacher multipliers at the country level and
##   restricted (null-imposed) score contributions q_i = X_i u0_i b1:
##
##     s_g  = sum_{i in g} q_i                     (country aggregate)
##     s_t  = sum_{i in t} q_i                     (year-month aggregate)
##     s_gt = sum_{i in g x t} q_i                 (cell aggregate; one obs/cell)
##     V_g = sum_g s_g^2,  V_t = sum_t s_t^2,  V_gt = sum_gt s_gt^2
##     se_tw = sqrt(V_g + V_t - V_gt)              (CGM two-way score CRVE)
##     t_obs = bhat / se_tw
##     bootstrap draw: u*_i = w_{g(i)} u0_i, hence
##       score*_target = sum_g w_g s_g
##       V_g* = V_g,  V_gt* = V_gt,  V_t* = sum_t (sum_{i in t} w_{g(i)} q_i)^2
##       se*_tw = sqrt(V_g + V_t* - V_gt)
##       t* = (sum_g w_g s_g) / se*_tw
##     p = (1 + #{|t*| >= |t_obs|}) / (B + 1),  MCSE = sqrt(p(1-p)/(B+1)),
##     q95 = quantile(|t*|, .95),  CI = bhat +/- q95 * se_tw.
##
## Degeneracy guard: with fewer than two time clusters the CGM decomposition is
## not identified (V_t and V_gt are not separately defined) and the routine
## reduces exactly to the country-only score wild cluster bootstrap used in
## code/reproduction/wcb_trade.R / Table S15 (checked by m5_validate.R, gate V3).
##
## method = "literal" implements the independent-multiplier formula (separate
## Rademacher draws for the two dimensions, three-term numerator, fixed se_tw).
## It is retained ONLY as a diagnostic: because the panel has one observation per
## country-month cell, V_gt is not negligible and Var(t*) becomes
## (V_g+V_t+V_gt)/(V_g+V_t-V_gt), so the resulting p-values are badly
## over-conservative.  They are not reported (see diagnostic_literal_vs_mnv.csv).
##
## Inputs : <data>/panel/prep_panel_fair.rds   (public first-round package file)
## Outputs: Table_S15d_twoway_wcb.csv, wcb_draws.csv (written by m5_run_all.R)
## ============================================================================

suppressPackageStartupMessages({
  library(fixest)
  library(data.table)
})

M5_CONTROLS <- c("ln_GDP_product", "ln_ER", "FTA_Dummy")
M5_CUT      <- as.Date("2019-03-01")
M5_SHOCKS3  <- c("GDELT", "ICEWS", "Phoenix")
M5_SHOCKS4  <- c("GDELT", "ICEWS", "Phoenix", "Tsinghua")
M5_B_DEFAULT <- 9999L
M5_SEED_BASE <- 20261115L
M5_SEED_STEP <- 1L

M5_NOTE <- paste0(
  "FINAL; primary = multiway score WCB (country-clustered multipliers + two-way ",
  "score CRVE studentisation; null imposed; validation in validation.txt: ",
  "var(t*) 0.957-1.050, null-simulation rejection rate at 5% 4.4% pooled over ",
  "500 datasets x 3 cells, B = 999). The independent-multiplier variant is ",
  "over-dispersed on this panel (one observation per country-month cell; see ",
  "diagnostic_literal_vs_mnv.csv) and is not reported. ",
  "p_wcr_twoway = boottest-style sensitivity (observed t over the two-way CRVE ",
  "from unrestricted residuals), not the primary p; p_wcr can be smaller than ",
  "the asymptotic p (scale mismatch) and is a scale diagnostic only. Common ",
  "window 2002-01..2019-03.")

M5_METHOD <- "multiway score WCB (country-bootstrap + two-way score CRVE)"

## ---- 1. panel preparation (identical sample construction to Table 3 Panel B) ----
m5_prepare_panel <- function(data_dir) {
  f <- file.path(data_dir, "panel", "prep_panel_fair.rds")
  if (!file.exists(f)) stop("missing input: ", f, call. = FALSE)
  PF <- readRDS(f)
  PD <- PF$pd
  u_wide <- dcast(PD[, .(ISO, YearMonth, db, u_Agg)],
                  ISO + YearMonth ~ db, value.var = "u_Agg")
  W <- merge(PD[db == "GDELT", .(ISO, Country, YearMonth, Trade_Total, Trade_Imports,
                                 Trade_Exports, ln_GDP_product, ln_ER, FTA_Dummy)],
             u_wide, by = c("ISO", "YearMonth"))
  TS_ISO <- unique(PD[db == "Tsinghua" & !is.na(Pol_Agg), ISO])
  W[, ts_cov := ISO %in% TS_ISO]
  W <- W[YearMonth <= M5_CUT]
  setorder(W, ISO, YearMonth)
  list(W = W, ts_iso = TS_ISO, PD = PD)
}

## ---- 2. the 21 Panel B cells (ids follow Table S15c rows B01..B21) ----
m5_model_specs <- function() {
  rows <- list()
  k <- 0L
  for (outcome in c("Trade_Total", "Trade_Imports", "Trade_Exports")) {
    for (family in c("3db", "4db")) {
      shocks <- if (family == "3db") M5_SHOCKS3 else M5_SHOCKS4
      for (target in shocks) {
        k <- k + 1L
        rows[[k]] <- list(
          index    = k,
          id       = sprintf("B%02d_%s_%s_%s", k, family,
                             sub("^Trade_", "", outcome), target),
          family   = family,
          outcome  = outcome,
          database = target,
          target   = target,
          shocks   = shocks
        )
      }
    }
  }
  stopifnot(length(rows) == 21L)
  rows
}

## ---- 3. model matrix: shocks first (target in column 1) + controls + both FE ----
m5_make_X <- function(d, shocks, target) {
  rhs <- paste(c(shocks, M5_CONTROLS, "factor(ISO)", "factor(YearMonth)"),
               collapse = " + ")
  X <- model.matrix(as.formula(paste("~", rhs)), data = d)
  qrX <- qr(X)
  if (qrX$rank < ncol(X)) {           # drop aliased columns (intercept/FE redundancy)
    keep <- sort(qrX$pivot[seq_len(qrX$rank)])
    X <- X[, keep, drop = FALSE]
  }
  jt <- which(colnames(X) == target)
  if (length(jt) != 1L) stop("target column not found in design: ", target)
  X <- X[, c(jt, setdiff(seq_len(ncol(X)), jt)), drop = FALSE]
  X
}

## ---- 4. estimation + score components (no bootstrap) ----
## se_cluster  : "twoway" (reported) or "country" (wcb_trade.R replication)
## constant_time: TRUE forces the year-month clustering variable to a single
##               cluster (dimension-reduction check; kept only for validation)
m5_components <- function(d, spec, se_cluster = "twoway", constant_time = FALSE,
                          verbose = FALSE) {
  y      <- spec$outcome
  shocks <- spec$shocks
  target <- spec$target
  need   <- c(y, shocks, M5_CONTROLS)
  d <- d[complete.cases(d[, ..need])]
  d <- copy(d)
  setorder(d, ISO, YearMonth)
  d[, ISO := factor(ISO)]

  ## unrestricted model (reported estimate)
  fml_u <- as.formula(sprintf("%s ~ %s | ISO + YearMonth", y,
                              paste(c(shocks, M5_CONTROLS), collapse = " + ")))
  cl <- if (se_cluster == "twoway") ~ISO + YearMonth else ~ISO
  fit_u <- fepois(fml_u, data = d, cluster = cl, glm.iter = 100)
  ct    <- coeftable(fit_u)
  bhat  <- ct[target, "Estimate"]
  se_fix <- ct[target, "Std. Error"]
  p_fix  <- ct[target, "Pr(>|z|)"]

  ## restricted (null-imposed) model
  other  <- setdiff(shocks, target)
  fml_r  <- as.formula(sprintf("%s ~ %s | ISO + YearMonth", y,
                               paste(c(other, M5_CONTROLS), collapse = " + ")))
  fit_r  <- fepois(fml_r, data = d, glm.iter = 100)
  mu0    <- fitted(fit_r)
  u0     <- d[[y]] - mu0

  X  <- m5_make_X(d, shocks, target)
  Wm <- sqrt(pmax(mu0, 1e-8))
  A  <- crossprod(X * Wm)
  e1 <- numeric(ncol(X)); e1[1] <- 1
  b1 <- tryCatch(solve(A, e1), error = function(e) qr.solve(A, e1))

  ## score contributions and cluster aggregates
  s_all <- as.vector((X * u0) %*% b1)
  gvec  <- as.integer(d$ISO)
  tvec  <- if (constant_time) rep(1L, nrow(d)) else as.integer(factor(d$YearMonth))
  G     <- nlevels(d$ISO)
  Tn    <- length(unique(tvec))
  stopifnot(length(s_all) == nrow(d), max(gvec) == G, max(tvec) == Tn)

  Sg <- rowsum(s_all, gvec); s_g <- numeric(G)
  s_g[as.integer(rownames(Sg))] <- Sg[, 1]
  St <- rowsum(s_all, tvec); s_t <- numeric(Tn)
  s_t[as.integer(rownames(St))] <- St[, 1]
  key  <- (tvec - 1L) * G + gvec
  Sgt  <- rowsum(s_all, key)
  keys <- as.integer(rownames(Sgt))
  cells <- data.table(g = (keys - 1L) %% G + 1L,
                      t = (keys - 1L) %/% G + 1L,
                      s = as.vector(Sgt[, 1]))

  Vg  <- sum(s_g^2)
  Vt  <- sum(s_t^2)
  Vgt <- sum(cells$s^2)
  se_country <- sqrt(Vg)
  deg <- (Tn < 2L)                     # degeneracy guard (see header)
  var_tw <- Vg + Vt - Vgt
  se_tw <- if (deg) se_country else if (is.finite(var_tw) && var_tw > 0) sqrt(var_tw) else NA_real_
  t_obs <- bhat / se_tw

  ## mechanical check: two-way CRVE from UNRESTRICTED residuals (should match
  ## fixest's two-way SE up to its small-sample correction)
  mu_hat <- fitted(fit_u)
  u_hat  <- d[[y]] - mu_hat
  Wu     <- sqrt(pmax(mu_hat, 1e-8))
  Au     <- crossprod(X * Wu)
  Mu     <- X * u_hat
  meat   <- crossprod(rowsum(Mu, gvec)) + crossprod(rowsum(Mu, tvec)) -
            crossprod(rowsum(Mu, key))
  Ainv   <- tryCatch(solve(Au), error = function(e) qr.solve(Au))
  raw_crve <- as.numeric(e1 %*% Ainv %*% meat %*% Ainv %*% e1)
  ## the CGM two-way CRVE is not guaranteed to be positive semidefinite; when the
  ## scalar projection is negative report NA (diagnostic only, never used for p).
  se_crve_manual <- if (is.finite(raw_crve) && raw_crve > 0) sqrt(raw_crve) else NA_real_

  if (verbose) cat(sprintf("  %-24s n=%d G=%d T=%d se_fix=%.6f se_tw=%.6f ratio=%.3f\n",
                           spec$id, nrow(d), G, Tn, se_fix, se_tw, se_tw / se_fix))
  list(spec = spec, d = d, X = X, u0 = u0, mu0 = mu0, mu_hat = mu_hat,
       b1 = b1, s_all = s_all, s_g = s_g, s_t = s_t, cells = cells,
       gvec = gvec, tvec = tvec, G = G, T = Tn, degenerate = deg,
       Vg = Vg, Vt = Vt, Vgt = Vgt,
       bhat = bhat, se_fix = se_fix, p_fix = p_fix,
       se_country = se_country, se_tw = se_tw, t_obs = t_obs,
       se_crve_manual = se_crve_manual,
       n = nrow(d), countries = G, months = Tn)
}

## ---- 5. score wild cluster bootstrap ----
## method = "mnv"    : validated two-way WCB (bootstrap cluster = country, the
##                     smallest dimension; bootstrap two-way CRVE denominator)
##          "literal": independent multipliers on both dimensions, diagnostic only
## mode   = "twoway" : two-way studentisation (default)
##          "country": one-way country replication of wcb_trade.R
## draw_mode = "matrix" (fast) | "loop" (one sample() call per draw; exact RNG
##             call pattern of wcb_trade.R, needed for the S15 replay check)
## seed = NULL advances the current RNG stream without resetting it (used for
##        the sequential replay of wcb_trade.R's seed-20261115 draw stream).
m5_bootstrap <- function(comp, B = M5_B_DEFAULT, seed = M5_SEED_BASE,
                         mode = c("twoway", "country"),
                         method = c("mnv", "literal"),
                         draw_mode = c("matrix", "loop")) {
  mode <- match.arg(mode); method <- match.arg(method); draw_mode <- match.arg(draw_mode)
  if (mode == "twoway" && comp$degenerate) mode <- "country"

  G <- comp$G; Tn <- comp$T
  if (!is.null(seed)) set.seed(seed)

  if (mode == "country") {
    se <- sqrt(comp$Vg)
    if (draw_mode == "loop") {
      tstar <- numeric(B)
      for (b in seq_len(B)) {
        w <- sample(c(-1, 1), G, replace = TRUE)
        tstar[b] <- sum(w * comp$s_g) / se
      }
    } else {
      Wm <- matrix(sample(c(-1, 1), B * G, replace = TRUE), nrow = B, ncol = G)
      tstar <- as.vector(Wm %*% comp$s_g) / se
    }
    t_obs <- comp$bhat / se
  } else if (method == "mnv") {
    se <- comp$se_tw
    Vg <- comp$Vg; Vgt <- comp$Vgt
    S_cell <- matrix(0, nrow = G, ncol = Tn)
    S_cell[cbind(comp$cells$g, comp$cells$t)] <- comp$cells$s
    if (draw_mode == "loop") {
      tstar <- numeric(B)
      for (b in seq_len(B)) {
        w <- sample(c(-1, 1), G, replace = TRUE)
        num <- sum(w * comp$s_g)
        vt  <- sum(colSums(w * S_cell)^2)
        se_b <- sqrt(max(Vg + vt - Vgt, 0))
        tstar[b] <- num / se_b
      }
    } else {
      Wm <- matrix(sample(c(-1, 1), B * G, replace = TRUE), nrow = B, ncol = G)
      num <- as.vector(Wm %*% comp$s_g)
      Vt_b <- rowSums((Wm %*% S_cell)^2)
      se_b <- sqrt(pmax(Vg + Vt_b - Vgt, 0))
      tstar <- num / se_b
    }
    t_obs <- comp$bhat / se
  } else {                              # independent multipliers (diagnostic only)
    se <- comp$se_tw
    S_cell <- matrix(0, nrow = G, ncol = Tn)
    S_cell[cbind(comp$cells$g, comp$cells$t)] <- comp$cells$s
    if (draw_mode == "loop") {
      tstar <- numeric(B)
      for (b in seq_len(B)) {
        w <- sample(c(-1, 1), G, replace = TRUE)
        v <- sample(c(-1, 1), Tn, replace = TRUE)
        num <- sum(w * comp$s_g) + sum(v * comp$s_t) -
               sum(w * S_cell %*% v)
        tstar[b] <- num / se
      }
    } else {
      Wm <- matrix(sample(c(-1, 1), B * G, replace = TRUE), nrow = B, ncol = G)
      Vm <- matrix(sample(c(-1, 1), B * Tn, replace = TRUE), nrow = B, ncol = Tn)
      num <- as.vector(Wm %*% comp$s_g) + as.vector(Vm %*% comp$s_t) -
             rowSums((Wm %*% S_cell) * Vm)
      tstar <- num / se
    }
    t_obs <- comp$bhat / se
  }

  p    <- (1 + sum(abs(tstar) >= abs(t_obs))) / (B + 1)
  mcse <- sqrt(p * (1 - p) / (B + 1))
  q95  <- as.numeric(quantile(abs(tstar), 0.95, names = FALSE))
  ci_lo <- comp$bhat - q95 * se
  ci_hi <- comp$bhat + q95 * se
  list(t_obs = t_obs, tstar = tstar, p = p, mcse = mcse, q95 = q95,
       ci_lo = ci_lo, ci_hi = ci_hi, se_used = se, tstar_sd = sd(tstar),
       B = B, seed = seed, mode_used = mode, method = method)
}

## ---- 6. one full model ----
m5_run_model <- function(d, spec, B = M5_B_DEFAULT, seed = NULL,
                         draw_mode = "matrix", verbose = FALSE) {
  if (is.null(seed)) seed <- M5_SEED_BASE + M5_SEED_STEP * spec$index
  comp <- m5_components(d, spec, se_cluster = "twoway", verbose = verbose)
  bt   <- m5_bootstrap(comp, B = B, seed = seed, mode = "twoway",
                       method = "mnv", draw_mode = draw_mode)
  ## sensitivity (not the reported inference): boottest-style WCR t statistic,
  ## i.e. the observed t uses the two-way CRVE from the unrestricted residuals
  ## instead of the null-imposed score SE; the bootstrap t* draws are unchanged.
  t_obs_crve <- comp$bhat / comp$se_crve_manual
  p_wcr      <- (1 + sum(abs(bt$tstar) >= abs(t_obs_crve))) / (B + 1)
  mcse_wcr   <- sqrt(p_wcr * (1 - p_wcr) / (B + 1))
  row <- data.table(
    model        = spec$id,
    outcome      = spec$outcome,
    family       = spec$family,
    database     = spec$database,
    beta         = comp$bhat,
    se_twoway    = comp$se_fix,
    p_asymptotic_twoway = comp$p_fix,
    p_wcb_twoway = bt$p,
    p_wcr_twoway = p_wcr,
    ci_lo        = bt$ci_lo,
    ci_hi        = bt$ci_hi,
    mcse         = bt$mcse,
    n            = comp$n,
    countries    = comp$countries,
    months       = comp$months,
    B            = B,
    seed         = seed,
    note         = M5_NOTE,
    method       = M5_METHOD,
    status       = "FINAL",
    se_score_twoway       = comp$se_tw,
    se_ratio_score_vs_fix = comp$se_tw / comp$se_fix,
    se_crve_manual        = comp$se_crve_manual,
    t_obs                 = bt$t_obs,
    t_obs_crve            = t_obs_crve,
    mcse_wcr              = mcse_wcr,
    q95_abs_t             = bt$q95,
    tstar_sd              = bt$tstar_sd
  )
  draws <- data.table(model = spec$id, draw = seq_len(B), tstar = bt$tstar)
  list(row = row, draws = draws, comp = comp, bt = bt)
}

## ---- 7. run all 21 cells ----
m5_run_all <- function(data_dir, B = M5_B_DEFAULT,
                       draw_mode = "matrix", verbose = TRUE) {
  prep  <- m5_prepare_panel(data_dir)
  W     <- prep$W
  specs <- m5_model_specs()
  rows <- list(); draws <- list()
  for (sp in specs) {
    d <- if (sp$family == "3db") W else W[ts_cov == TRUE]
    if (verbose) cat(sprintf("[%2d/21] %s ...\n", sp$index, sp$id))
    r <- m5_run_model(d, sp, B = B, draw_mode = draw_mode, verbose = FALSE)
    rows[[sp$index]]  <- r$row
    draws[[sp$index]] <- r$draws
    if (verbose) cat(sprintf("        beta=%.6f two-way p=%.4f  score SE=%.6f  WCB p=%.4f (MCSE %.4f, sd t*=%.2f)\n",
                             r$row$beta, r$row$p_asymptotic_twoway,
                             r$row$se_score_twoway, r$row$p_wcb_twoway,
                             r$row$mcse, r$row$tstar_sd))
  }
  list(table = rbindlist(rows), draws = rbindlist(draws),
       specs = specs, prep = prep)
}

## ---- 8. write deliverables ----
m5_write_outputs <- function(res, outdir) {
  dir.create(outdir, recursive = TRUE, showWarnings = FALSE)
  fwrite(res$table, file.path(outdir, "Table_S15d_twoway_wcb.csv"))
  fwrite(res$draws, file.path(outdir, "wcb_draws.csv"))
  invisible(TRUE)
}
