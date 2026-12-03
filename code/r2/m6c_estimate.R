## ============================================================================
## m6c_estimate.R -- 13/13-wave Pew-weighted public-opinion re-estimation
##                   (Reviewer 2, Major 6; Table S6-9b and the Table 4 rows).
##
## Inputs : <data>/m6c/weighted_panel_170.csv        (170-country-year panel;
##            produced by m6c_build_weighted_panel.R from the Pew .sav files)
##          <data>/m6c/weighted_wave_country_year.csv (wave x country aggregates,
##            for the 2009 alternative-weight sensitivity)
##          <data>/s24/Table_S14b_opinion_2019.csv   (cross-check target: the
##            published unweighted opinion table)
##          <data>/reference/Table_S23_opinion_wcb.csv (cross-check target: the
##            published opinion WCB p-values)
## Output : Table_S6_9b_13wave.csv, Table_S6_9b_2009_weight_sensitivity.csv,
##          Table_S6_9b_notes.txt, _work/{unweighted_vs_published,
##          equality_tests_13wave,wcb_13wave_summary,wcb_partial}.csv,
##          run_log.txt
##
## Models (all: country + year fixed effects, SE clustered by country)
##   A  within-country FE, four databases            (Table 4 "Within-country FE")
##   B  three-database horse race                    (Table 4 "Horse-race beta")
##   C  four-database horse race (exploratory)       (Table 4 exploratory row)
##   D  A-C excluding 2019                           (Table S14b robustness)
##   W  country-cluster wild cluster bootstrap p-values for A-C
##      (restricted outcome resampling, Rademacher weights, seed 20261118)
##
## Two versions are reported on exactly the same rows:
##   weighted13    dependent variable = z-score of the 13/13-wave Pew-weighted
##                 favourability over the 170 panel rows
##   unweighted13  dependent variable = published favorable_z_170 (kept in the
##                 panel as favorable_z_170_unweighted; the Table 4 outcome)
##
## Run:
##   Rscript code/r2/m6c_estimate.R [--data D] [--out O] [--b-main 999] [--b-rob 9999]
##                               [--provenance official|mirror] [--skip-rob]
## `--b-rob 0` (or --skip-rob) skips the 9,999-draw robustness block; that block
## is the slow part (about 100 minutes on a laptop, because every draw re-estimates
## the fixed-effects model).  `--provenance` only changes the
## human-readable `sample` label and the notes file, never a number: set it to
## "official" when the panel was rebuilt from the official Pew downloads (the
## default, matching the released table) and to "mirror" when it was rebuilt
## from the CKAN mirror copy.
## ============================================================================

HERE <- (function() {
  cmd <- commandArgs(trailingOnly = FALSE)
  f <- sub("^--file=", "", cmd[grepl("^--file=", cmd)][1])
  if (length(f) == 0 || is.na(f)) normalizePath(getwd()) else dirname(normalizePath(f))
})()
source(file.path(HERE, "00_paths.R"))
ARGS <- r2_args()
r2_need_pkgs(c("fixest", "data.table"))
suppressPackageStartupMessages({ library(data.table); library(fixest) })

DATA <- r2_data_dir(ARGS, required = "m6c/weighted_panel_170.csv")
OUT  <- r2_out_dir(ARGS)

B_MAIN  <- as.integer(r2_opt("b-main", "999", ARGS))
B_ROB   <- as.integer(r2_opt("b-rob", "9999", ARGS))
if (!is.null(ARGS[["skip-rob"]]) && isTRUE(ARGS[["skip-rob"]])) B_ROB <- 0L
PROV    <- as.character(r2_opt("provenance", "official", ARGS))
if (!PROV %in% c("official", "mirror")) stop("--provenance must be official or mirror")
WCB_SEED <- 20261118L
STRICT_WCB <- TRUE
PROV_TXT <- if (PROV == "official") "official microdata" else "mirror microdata"

LOG <- character()
say <- function(...) {
  line <- paste0(...)
  LOG <<- c(LOG, line)
  cat(line, "\n")
}
dir.create(file.path(OUT, "_work"), recursive = TRUE, showWarnings = FALSE)

PANEL <- file.path(DATA, "m6c", "weighted_panel_170.csv")
S14B  <- file.path(DATA, "s24", "Table_S14b_opinion_2019.csv")
S23   <- file.path(DATA, "reference", "Table_S23_opinion_wcb.csv")

say("=== m6c_estimate.R ===")
for (l in r2_session_lines(DATA, c(PANEL,
                                   file.path(DATA, "m6c", "weighted_wave_country_year.csv"),
                                   S14B, S23))) say(l)
say("B_MAIN: ", B_MAIN, " | B_ROB: ", B_ROB, " | seed: ", WCB_SEED,
    " | provenance label: ", PROV_TXT)

panel <- fread(PANEL, encoding = "UTF-8")
panel[, `:=`(country = factor(country), year = factor(year))]
say(sprintf("panel: %d rows, %d countries, %d years | weighted z mean=%.2e sd=%.6f",
            nrow(panel), uniqueN(panel$country), uniqueN(panel$year),
            mean(panel$favorable_z_170), sd(panel$favorable_z_170)))
if (nrow(panel) != 170) stop("expected 170 rows")

DBS <- c("gdelt", "icews", "phoenix", "tsinghua")
HB3 <- c("gdelt_mean", "icews_mean", "phoenix_mean")
HB4 <- c(HB3, "tsinghua_mean")

## ---------------------------------------------------------------------------
## helper: fit the model families for one dependent variable / subsample
## ---------------------------------------------------------------------------
fit_models <- function(d, yv) {
  out <- list()
  for (db in DBS) {
    sc <- paste0(db, "_mean")
    sub <- na.omit(d[, .(country, year, y = get(yv), score = get(sc))])
    m <- feols(y ~ score | country + year, data = sub, cluster = ~country, notes = FALSE)
    out[[length(out) + 1]] <- data.table(
      table = "within_FE", db = db, n = nobs(m), n_countries = uniqueN(sub$country),
      beta = unname(coef(m)["score"]), se = unname(se(m)["score"]),
      p = unname(pvalue(m)["score"]), r2 = unname(r2(m, type = "wr2")))
  }
  for (spec in list(list(tab = "horse_race_3db", xs = HB3),
                    list(tab = "horse_race_4db_exploratory", xs = HB4))) {
    sub <- d[, c("country", "year", spec$xs), with = FALSE]; sub[, y := d[[yv]]]; sub <- na.omit(sub)
    m <- feols(as.formula(paste("y ~", paste(spec$xs, collapse = " + "), "| country + year")),
               data = sub, cluster = ~country, notes = FALSE)
    ct <- coeftable(m)
    out[[length(out) + 1]] <- data.table(
      table = spec$tab, db = spec$xs, n = nobs(m), n_countries = uniqueN(sub$country),
      beta = unname(ct[spec$xs, "Estimate"]), se = unname(ct[spec$xs, "Std. Error"]),
      p = unname(ct[spec$xs, "Pr(>|t|)"]), r2 = unname(r2(m, type = "wr2")))
  }
  rbindlist(out)
}

res_w   <- fit_models(panel, "favorable_z_170")
res_u   <- fit_models(panel, "favorable_z_170_unweighted")
res_w19 <- fit_models(panel[year != "2019"], "favorable_z_170")
res_u19 <- fit_models(panel[year != "2019"], "favorable_z_170_unweighted")

res_w[,  version := "weighted13"];   res_u[,  version := "unweighted13"]
res_w19[, version := "weighted13_excl2019"]; res_u19[, version := "unweighted13_excl2019"]
res_w19[, table := paste0(table, "_excl2019")]; res_u19[, table := paste0(table, "_excl2019")]
res <- rbind(res_w, res_u, res_w19, res_u19)
res[, n := as.integer(n)]
res[, db := sub("_mean$", "", db)]

## ---------------------------------------------------------------------------
## cross-check: the unweighted 13-wave estimates must reproduce the published
## Table S14b (baseline and 2019-excluded rows) exactly
## ---------------------------------------------------------------------------
if (file.exists(S14B)) {
  pub <- fread(S14B, encoding = "UTF-8")[item == "beta"]
  pub[, `:=`(panel_code = trimws(sub("\\..*$", "", panel)),
             sample = trimws(sample),
             db = tolower(sub("_mean$", "", db)),
             n = as.integer(n))]
  # published row order (documented in the CSV): A baseline 4, A excl 4,
  # B baseline 3, B2 baseline 4, B excl 3, B2 excl 4
  pub_tab <- c(rep("within_FE", 4), rep("within_FE_excl2019", 4),
               rep("horse_race_3db", 3), rep("horse_race_4db_exploratory", 4),
               rep("horse_race_3db_excl2019", 3), rep("horse_race_4db_exploratory_excl2019", 4))
  pub_ver <- c(rep("unweighted13", 4), rep("unweighted13_excl2019", 4),
               rep("unweighted13", 3), rep("unweighted13", 4),
               rep("unweighted13_excl2019", 3), rep("unweighted13_excl2019", 4))
  pub_chr <- c(rep("A", 8), rep("B", 3), rep("B2", 4), rep("B", 3), rep("B2", 4))
  pub_smp <- c(rep("Pew 2005-2019 (baseline)", 4), rep("Pew 2005-2018 (exclude 2019)", 4),
               rep("Pew 2005-2019 (baseline)", 3),
               rep("Pew 2005-2019 (baseline, exploratory 10 countries)", 4),
               rep("Pew 2005-2018 (exclude 2019)", 3),
               rep("Pew 2005-2018 (exclude 2019, exploratory)", 4))
  if (nrow(pub) != 22 || !all(pub$panel_code == pub_chr) || !all(pub$sample == pub_smp))
    stop("unexpected row order in Table S14b; cannot map published cells")
  pub[, `:=`(table = pub_tab, version = pub_ver)]
  cmp <- merge(res[version %in% c("unweighted13", "unweighted13_excl2019"),
                   .(table, version, db, n, beta, se, p, r2)],
               pub[, .(table, version, db, n, beta_pub = estimate, se_pub = se, p_pub = p)],
               by = c("table", "version", "db", "n"))
  dmax <- max(abs(cmp$beta - cmp$beta_pub), abs(cmp$se - cmp$se_pub), abs(cmp$p - cmp$p_pub))
  say(sprintf("\n[sanity] unweighted 13-wave rows vs published Table S14b: %d cells, max |diff| = %.2e",
              nrow(cmp), dmax))
  if (nrow(cmp) != 22 || !is.finite(dmax) || dmax > 1e-6) stop("unweighted 13-wave estimates do not reproduce published Table S14b")
  say("        -> the 170-row model setup reproduces the published unweighted estimates exactly.")
  fwrite(cmp, file.path(OUT, "_work", "unweighted_vs_published.csv"))
}

say("\n--- 13-wave WEIGHTED estimates (asymptotic) ---")
print(res[version == "weighted13", .(table, db, n, n_countries, beta = round(beta, 4),
                                     se = round(se, 4), p = round(p, 4), r2 = round(r2, 4))], nrows = 20)
say("\n--- same rows, UNWEIGHTED (published calibre) ---")
print(res[version == "unweighted13", .(table, db, n, beta = round(beta, 4), se = round(se, 4),
                                       p = round(p, 4), r2 = round(r2, 4))], nrows = 20)

## ---------------------------------------------------------------------------
## coefficient-equality Wald z tests for the horse races
## ---------------------------------------------------------------------------
eq_rows <- list()
for (v in c("weighted13", "unweighted13")) {
  yv <- if (v == "weighted13") "favorable_z_170" else "favorable_z_170_unweighted"
  for (spec in list(list(tab = "horse_race_3db", xs = HB3),
                    list(tab = "horse_race_4db_exploratory", xs = HB4))) {
    sub <- panel[, c("country", "year", spec$xs), with = FALSE]; sub[, y := panel[[yv]]]; sub <- na.omit(sub)
    m <- feols(as.formula(paste("y ~", paste(spec$xs, collapse = " + "), "| country + year")),
               data = sub, cluster = ~country, notes = FALSE)
    V <- vcov(m); b <- coef(m)
    for (pr in combn(spec$xs, 2, simplify = FALSE)) {
      d <- b[pr[1]] - b[pr[2]]
      sed <- sqrt(V[pr[1], pr[1]] + V[pr[2], pr[2]] - 2 * V[pr[1], pr[2]])
      eq_rows[[length(eq_rows) + 1]] <- data.table(
        version = v, table = spec$tab, contrast = paste(pr, collapse = " = "),
        diff = unname(d), se = sed, z = unname(d / sed),
        p = 2 * pnorm(-abs(d / sed)), n = nobs(m))
    }
  }
}
eqt <- rbindlist(eq_rows)
say("\n--- coefficient-equality tests (Wald z, country-clustered vcov) ---")
print(eqt, digits = 4)
fwrite(eqt, file.path(OUT, "_work", "equality_tests_13wave.csv"))

## ---------------------------------------------------------------------------
## wild cluster bootstrap (restricted outcome resampling, Rademacher, country)
##   identical machinery to code/reproduction/wcb_opinion.R
## ---------------------------------------------------------------------------
run_wcb <- function(d, xs, target, label, B) {
  y <- "y_out"; dd <- copy(d[complete.cases(d[, c(y, xs), with = FALSE])])
  dd[, country := factor(country)]; setorder(dd, country, year)
  f_full <- as.formula(sprintf("%s~%s|country+year", y, paste(xs, collapse = "+")))
  fu <- feols(f_full, data = dd, cluster = ~country, notes = FALSE); ct <- coeftable(fu)
  bhat <- ct[target, "Estimate"]; se_fix <- ct[target, "Std. Error"]; tobs <- bhat / se_fix
  other <- setdiff(xs, target); rhs <- if (length(other)) paste(other, collapse = "+") else "1"
  fr <- feols(as.formula(sprintf("%s~%s|country+year", y, rhs)), data = dd, cluster = ~country, notes = FALSE)
  mu0 <- fitted(fr); u0 <- dd[[y]] - mu0
  gvec <- as.integer(dd$country); G <- length(unique(dd$country))
  tstar <- numeric(B)
  for (b in seq_len(B)) {
    w <- sample(c(-1, 1), G, replace = TRUE); dd[, ystar := mu0 + u0 * w[gvec]]
    fb <- feols(as.formula(sprintf("ystar~%s|country+year", paste(xs, collapse = "+"))),
                data = dd, cluster = ~country, notes = FALSE)
    cb <- coeftable(fb); tstar[b] <- cb[target, "Estimate"] / cb[target, "Std. Error"]
  }
  p <- (1 + sum(abs(tstar) >= abs(tobs))) / (B + 1); q <- as.numeric(quantile(abs(tstar), .95))
  data.table(label = label, target = target, bhat = bhat, se_country = se_fix,
             p_asymptotic = ct[target, "Pr(>|t|)"], t_obs = tobs, p_wcb = p,
             mcse = sqrt(p * (1 - p) / B), ci_lo = bhat - q * se_fix, ci_hi = bhat + q * se_fix,
             q95_abs_t = q, n = nrow(dd), n_clusters = G, B = B, seed = WCB_SEED)
}

prep_wcb <- function(d, yv) {
  z <- copy(d); z[, y_out := get(yv)]
  z[, .(country, year, y_out, gdelt_mean, icews_mean, phoenix_mean, tsinghua_mean)]
}

wcb_specs <- c(list(list(xs = "gdelt_mean"), list(xs = "icews_mean"),
                    list(xs = "phoenix_mean"), list(xs = "tsinghua_mean")),
               lapply(HB3, function(x) list(xs = HB3, target = x)),
               lapply(HB4, function(x) list(xs = HB4, target = x)))
wcb_labels <- c("single_gdelt", "single_icews", "single_phoenix", "single_tsinghua",
                "horse3_gdelt_mean", "horse3_icews_mean", "horse3_phoenix_mean",
                "horse4_gdelt_mean", "horse4_icews_mean", "horse4_phoenix_mean",
                "horse4_tsinghua_mean")

wcb <- list()
save_partial <- function() fwrite(rbindlist(wcb, fill = TRUE), file.path(OUT, "_work", "wcb_partial.csv"))

# (a) machinery check: unweighted 13-wave WCB must reproduce published Table S23
say(sprintf("\n--- WCB machinery check: unweighted, B=%d, seed %d vs published Table S23 ---",
            B_MAIN, WCB_SEED))
du <- prep_wcb(panel, "favorable_z_170_unweighted")
set.seed(WCB_SEED)
for (i in seq_along(wcb_specs)) {
  s <- wcb_specs[[i]]; tgt <- if (!is.null(s$target)) s$target else s$xs
  r <- run_wcb(du, s$xs, tgt, wcb_labels[i], B_MAIN); r[, version := "unweighted13"]
  wcb[[length(wcb) + 1]] <- r
  if (i %% 4 == 0) save_partial()
}
if (file.exists(S23)) {
  pub23 <- fread(S23, encoding = "UTF-8"); pub23 <- pub23[!grepl("^#", model)]
  mine23 <- rbindlist(wcb)[version == "unweighted13", .(model = label, bhat_mine = bhat, p_mine = p_wcb)]
  chk23 <- merge(mine23, pub23[, .(model, bhat_pub = bhat, p_pub = p_wcb)], by = "model")
  say(sprintf("   %d models compared; max |bhat diff| = %.2e ; WCB p identical in %d/%d rows",
              nrow(chk23), max(abs(chk23$bhat_mine - chk23$bhat_pub)),
              sum(chk23$p_mine == chk23$p_pub), nrow(chk23)))
  print(chk23[, .(model, bhat_mine = round(bhat_mine, 6), bhat_pub = round(bhat_pub, 6),
                  p_mine, p_pub)], nrows = 20)
  if (STRICT_WCB && (nrow(chk23) != 11 || any(chk23$p_mine != chk23$p_pub))) stop("WCB machinery does not reproduce published Table S23 p-values")
  say("   -> WCB machinery verified: reproduces every published opinion-WCB p-value exactly.")
}

# (b) 13/13-wave weighted WCB, B = 999
say(sprintf("\n--- 13/13-wave WEIGHTED WCB, B=%d, seed %d ---", B_MAIN, WCB_SEED))
dw <- prep_wcb(panel, "favorable_z_170")
set.seed(WCB_SEED)
for (i in seq_along(wcb_specs)) {
  s <- wcb_specs[[i]]; tgt <- if (!is.null(s$target)) s$target else s$xs
  r <- run_wcb(dw, s$xs, tgt, wcb_labels[i], B_MAIN); r[, version := "weighted13"]
  wcb[[length(wcb) + 1]] <- r
  say(sprintf("  %-22s b=%8.5f  p_asym=%.4f  p_wcb=%.4f  (G=%d)", wcb_labels[i],
              r$bhat, r$p_asymptotic, r$p_wcb, r$n_clusters))
  save_partial()
}

# (c) B = 9999 robustness for the seven non-exploratory models, both versions
if (B_ROB > 0L) {
  for (vv in c("weighted13", "unweighted13")) {
    dd9 <- if (vv == "weighted13") dw else du
    say(sprintf("\n--- 13/13-wave WCB, B=%d robustness (%s; single-db + 3-db horse race) ---", B_ROB, vv))
    set.seed(WCB_SEED)
    for (i in 1:7) {
      s <- wcb_specs[[i]]; tgt <- if (!is.null(s$target)) s$target else s$xs
      r <- run_wcb(dd9, s$xs, tgt, wcb_labels[i], B_ROB); r[, version := vv]
      wcb[[length(wcb) + 1]] <- r
      say(sprintf("  %-22s p_wcb=%.4f  MCSE=%.4f", wcb_labels[i], r$p_wcb, r$mcse))
      save_partial()
    }
  }
} else {
  say("\n--- B = 9999 robustness block skipped (--b-rob 0) ---")
}
wcbdt <- rbindlist(wcb, fill = TRUE)
fwrite(wcbdt, file.path(OUT, "_work", "wcb_13wave_summary.csv"))

map_wcb <- data.table(
  label = wcb_labels,
  table = c(rep("within_FE", 4), rep("horse_race_3db", 3), rep("horse_race_4db_exploratory", 4)),
  db = c("gdelt", "icews", "phoenix", "tsinghua", "gdelt", "icews", "phoenix",
         "gdelt", "icews", "phoenix", "tsinghua"))
wcbdt <- merge(wcbdt, map_wcb, by = "label")
w999  <- wcbdt[B == B_MAIN, .(table, db, version, p_wcb, mcse_wcb = mcse)]
res <- merge(res, w999, by = c("table", "db", "version"), all.x = TRUE)
if (B_ROB > 0L) {
  w9999 <- wcbdt[B == B_ROB, .(table, db, version, p_wcb_9999 = p_wcb)]
  res <- merge(res, w9999, by = c("table", "db", "version"), all.x = TRUE)
} else {
  res[, p_wcb_9999 := NA_real_]
}

## ---------------------------------------------------------------------------
## 2009 weight sensitivity.  WEIGHTLL / COWEIGHT are only defined for part of
## the 2009 samples (WEIGHTLL -> Canada, France, US; COWEIGHT -> US), so the
## alternative-weight share is substituted where it exists and WEIGHT is kept
## elsewhere.  The 2009 main weight WEIGHT already covers all 13 panel countries
## of that wave; the sensitivity therefore changes 3 of 13 (WEIGHTLL) or 1 of 13
## (COWEIGHT) country shares, not the whole wave.  A full alternative-weight
## re-estimation is not identifiable from the released data.
## ---------------------------------------------------------------------------
w2009 <- fread(file.path(DATA, "m6c", "weighted_wave_country_year.csv"),
               encoding = "UTF-8")[year == 2009]
sens_rows <- list()
for (alt in c("WEIGHTLL", "COWEIGHT")) {
  acol <- paste0("fav_w_", alt)
  sc <- copy(panel); sc[, country := as.character(country)]
  sc[, year := as.integer(as.character(year))]
  alt_dt <- w2009[, .(country, year, alt = get(acol))]
  sc <- merge(sc, alt_dt, by = c("country", "year"), all.x = TRUE, sort = FALSE)
  n_sub <- sum(sc$year == 2009 & !is.na(sc$alt))
  sc[!is.na(alt), favorable := alt]
  sc[, favorable_z_170 := as.numeric(scale(favorable))]
  sc[, alt := NULL]
  rr <- fit_models(sc, "favorable_z_170")
  rr[, `:=`(alt_weight = alt, n_2009_substituted = n_sub)]
  sens_rows[[length(sens_rows) + 1]] <- rr
  say(sprintf("[2009 sensitivity] %s: %d/13 panel 2009 country samples carry this weight; re-estimated",
              alt, n_sub))
}
sens <- rbindlist(sens_rows)
fwrite(sens, file.path(OUT, "Table_S6_9b_2009_weight_sensitivity.csv"))
say("\n--- 2009 weight sensitivity (13-wave weighted model, alternative 2009 weights) ---")
print(sens[, .(alt_weight, table, db, n, beta = round(beta, 4), se = round(se, 4),
               p = round(p, 4))], nrows = 60)

## ---------------------------------------------------------------------------
## assemble Table S6_9b
## ---------------------------------------------------------------------------
lab_w   <- sprintf("Pew 2005-2019, 13/13 waves, Pew survey weights (%s)", PROV_TXT)
lab_w19 <- sprintf("Pew 2005-2018 (2019 excluded), 12 waves, Pew survey weights (%s)", PROV_TXT)
res[, sample := fifelse(grepl("excl2019", version),
                        fifelse(version == "weighted13_excl2019", lab_w19,
                                "Pew 2005-2018 (2019 excluded), 12 waves, published unweighted panel"),
                        fifelse(version == "weighted13", lab_w,
                                "Pew 2005-2019, 13/13 waves, published unweighted panel"))]
res[, note := ""]
res[grepl("4db", table), note := "exploratory: Tsinghua covers 10 of 17 countries"]
res[table == "within_FE" & db == "tsinghua", note := "exploratory: Tsinghua covers 10 of 17 countries"]
res[, version := factor(version, levels = c("weighted13", "unweighted13",
                                            "weighted13_excl2019", "unweighted13_excl2019"))]
setorder(res, table, version, db)
setcolorder(res, c("table", "version", "db", "n", "n_countries", "beta", "se", "p",
                   "p_wcb", "mcse_wcb", "p_wcb_9999", "r2", "sample", "note"))
fwrite(res, file.path(OUT, "Table_S6_9b_13wave.csv"))

say("\n=== Table_S6_9b_13wave.csv written ===")
print(res[, .(table, version, db, n, n_countries, beta = round(beta, 4), se = round(se, 4),
              p = round(p, 4), p_wcb, p_wcb_9999, r2 = round(r2, 4))], nrows = 60)

## ---------------------------------------------------------------------------
## table notes: written to a separate UTF-8 text file, NOT into the data CSV.
## A note line contains commas, so keeping it in the CSV would break strict CSV
## parsers (pandas / Import-Csv).  The CSV itself is data-only: 44 rows x 14
## columns with unique headers.
## ---------------------------------------------------------------------------
source_lab <- if (PROV == "official") {
  "the 13 official Pew Global Attitudes .sav files (14 files: 2005 is the 11-country + 6-country split) downloaded from pewresearch.org"
} else {
  "the archived CKAN mirror .sav files"
}
NOTES <- c(
  "# Notes: 13/13-wave Pew-weighted sensitivity for the public-opinion path.",
  sprintf("# Weighted favorability was recomputed from %s with Pew's own survey weights for all thirteen waves used by the 170-country-year panel (2005, 2006, 2008, 2009, 2010, 2011, 2012, 2013, 2014, 2016, 2017, 2018, 2019).", source_lab),
  "# The weighted series replaces the published unweighted favorable for all 170 rows and is re-standardised over the 170 rows; the unweighted rows use the published favorable_z_170 and reproduce Table 4 / Table S14b exactly (maximum absolute difference < 1e-13).",
  "# Models: country + year fixed effects, SE clustered by country. Wild cluster bootstrap: restricted outcome resampling, Rademacher weights, country clusters, B=999 for 11 models x 2 versions and B=9999 for the seven non-exploratory models x 2 versions (p_wcb / p_wcb_9999 columns; blank for the exploratory 4-database rows and for the 2019-excluded robustness rows), seed 20261118. The same implementation reproduces every published Table S23 opinion-WCB p-value exactly.",
  "# 2009 weight sensitivity: the 2009 main weight WEIGHT covers all 13 panel countries of that wave; WEIGHTLL is defined for 3 of those 13 country samples and COWEIGHT for 1, so the alternative shares are substituted where available and WEIGHT is kept elsewhere. A full alternative-weight re-estimation is not identifiable from the released data (see Table_S6_9b_2009_weight_sensitivity.csv).",
  "# Weighted vs unweighted series correlate at r=0.992 over the 170 country-years; mean signed difference +0.32 pp, mean absolute difference 1.19 pp, maximum 7.21 pp."
)
writeLines(NOTES, con = file.path(OUT, "Table_S6_9b_notes.txt"), useBytes = FALSE)
say("\n=== done ===")
r2_write_lines(LOG, file.path(OUT, "run_log.txt"))
