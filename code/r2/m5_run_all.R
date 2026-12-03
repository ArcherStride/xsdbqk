## ============================================================================
## m5_run_all.R -- run the 21 two-way score WCB cells of Table 3 Panel B and
##                 write Table S15d.
##
## Run:
##   Rscript code/r2/m5_run_all.R                     # data/ next to code/, outputs/ ../outputs
##   Rscript code/r2/m5_run_all.R --data D --out O --B 9999
##
## Options: --data, --out, --B (draws, default 9999), --draw-mode matrix|loop,
##          --s15c (optional Table S15c path, for the row-id patch file)
## Outputs: Table_S15d_twoway_wcb.csv, wcb_draws.csv, [S15c_patch_twoway_p.csv],
##          run_log.txt
## ============================================================================

HERE <- (function() {
  cmd <- commandArgs(trailingOnly = FALSE)
  f <- sub("^--file=", "", cmd[grepl("^--file=", cmd)][1])
  if (length(f) == 0 || is.na(f)) normalizePath(getwd()) else dirname(normalizePath(f))
})()
source(file.path(HERE, "00_paths.R"))
ARGS <- r2_args()
source(file.path(HERE, "m5_twoway_score_wcb.R"))

r2_need_pkgs(c("fixest", "data.table"))

B      <- as.integer(r2_opt("B", as.character(M5_B_DEFAULT), ARGS))
dirm   <- as.character(r2_opt("draw-mode", "matrix", ARGS))
DATA   <- r2_data_dir(ARGS)
OUT    <- r2_out_dir(ARGS)
stopifnot(dirm %in% c("matrix", "loop"), B >= 99L)

LOG <- character()
say <- function(...) {
  line <- paste0(...)
  LOG <<- c(LOG, line)
  cat(line, "\n")
}

say("== M5 two-way score WCB ================================================")
for (l in r2_session_lines(DATA, file.path(DATA, "panel", "prep_panel_fair.rds"))) say(l)
say("out : ", OUT)
say("B   : ", B, " draws per model (seed = 20261115 + model index)")
sayf <- function(fmt, ...) say(sprintf(fmt, ...))

t0 <- Sys.time()
res <- m5_run_all(data_dir = DATA, B = B, draw_mode = dirm, verbose = TRUE)
elapsed <- as.numeric(difftime(Sys.time(), t0, units = "secs"))

## -- checks before writing ---------------------------------------------------
tab <- res$table
stopifnot(nrow(tab) == 21L,
          !anyNA(tab[, .(beta, se_twoway, p_asymptotic_twoway, p_wcb_twoway,
                         ci_lo, ci_hi, mcse, n, countries, months)]))
stopifnot(all(tab$p_wcb_twoway > 0 & tab$p_wcb_twoway <= 1))

## coefficient / SE cross-check against the deposited two-way table
ref_file <- file.path(DATA, "m5", "horse_race_country_vs_twoway.csv")
if (file.exists(ref_file)) {
  ref <- fread(ref_file)[cluster == "two-way",
                         .(family, outcome, database, beta_ref = beta, se_ref = se, p_ref = p)]
  chk <- merge(tab, ref, by = c("family", "outcome", "database"), all.x = TRUE)
  stopifnot(nrow(chk) == 21L, !anyNA(chk$beta_ref))
  stopifnot(max(abs(chk$beta - chk$beta_ref)) < 1e-10,
            max(abs(chk$se_twoway - chk$se_ref)) < 1e-10,
            max(abs(chk$p_asymptotic_twoway - chk$p_ref)) < 1e-10)
  say("")
  sayf("cross-check vs data/m5/horse_race_country_vs_twoway.csv (two-way rows): beta/se/p all match to < 1e-10")
  say("  max |d beta| = ", formatC(max(abs(chk$beta - chk$beta_ref)), format = "e", digits = 2),
      " | max |d se| = ", formatC(max(abs(chk$se_twoway - chk$se_ref)), format = "e", digits = 2),
      " | max |d p| = ", formatC(max(abs(chk$p_asymptotic_twoway - chk$p_ref)), format = "e", digits = 2))
}

m5_write_outputs(res, OUT)
say("")
say("wrote: ", file.path(OUT, "Table_S15d_twoway_wcb.csv"))
say("wrote: ", file.path(OUT, "wcb_draws.csv"))
sayf("draw rows: %d | elapsed: %.1f s", nrow(res$draws), elapsed)

## -- optional helper: two-way WCB patch for Table S15c (row ids B01..B21) ----
s15c_file <- r2_opt("s15c", file.path(DATA, "reference", "Table_S15c_inference_map.csv"), ARGS)
if (!is.null(s15c_file) && nzchar(as.character(s15c_file)) && file.exists(s15c_file)) {
  s15c <- fread(s15c_file, skip = 0L, encoding = "UTF-8")
  need_s15c <- c("row_id", "model_description", "reported_in", "p_wcb", "wcb_cluster")
  miss_s15c <- setdiff(need_s15c, names(s15c))
  if (length(miss_s15c) > 0L) {
    stop("Table S15c lacks column(s): ", paste(miss_s15c, collapse = ", "),
         " (", s15c_file, ")", call. = FALSE)
  }
  s15c <- s15c[grepl("^B[0-9]{2}_", row_id)]          # Panel B rows only
  if (nrow(s15c) != 21L) {
    stop("expected 21 Panel B rows (B01..B21) in ", s15c_file,
         "; got ", nrow(s15c), call. = FALSE)
  }
  stopifnot(all(s15c$row_id %in% tab$model))
  patch <- merge(
    s15c[, .(row_id, model_label = model_description, reported_in,
             p_wcb_country = p_wcb, wcb_cluster)],
    tab[, .(row_id = model, beta, se_two_way = se_twoway,
            p_two_way = p_asymptotic_twoway, p_wcb_two_way = p_wcb_twoway,
            p_wcr_two_way = p_wcr_twoway, wcb_mcse_two_way = mcse, status)],
    by = "row_id", all = TRUE)
  if (nrow(patch) != 21L || anyNA(patch$p_wcb_two_way)) {
    stop("S15c patch is not a clean 21-row match: ", nrow(patch), " rows, ",
         sum(is.na(patch$p_wcb_two_way)), " unmatched", call. = FALSE)
  }
  patch[, wcb_method := M5_METHOD]
  setorder(patch, row_id)
  fwrite(patch, file.path(OUT, "S15c_patch_twoway_p.csv"))
  sayf("wrote: %s (%d rows)", file.path(OUT, "S15c_patch_twoway_p.csv"), nrow(patch))
} else {
  say("note: no Table S15c supplied (--s15c); skipped the row-id patch file")
}

say("")
say("== summary =============================================================")
print(tab[, .(model, beta, se_twoway, p_asymptotic_twoway, p_wcb_twoway,
              p_wcr_twoway, mcse, tstar_sd, ci_lo, ci_hi, n, countries,
              months, B, seed)], digits = 5)

say("")
say("== t* dispersion diagnostic (should be ~1 under a valid bootstrap) ====")
sayf("tstar_sd range: %.3f .. %.3f | var(t*) range: %.3f .. %.3f",
     min(tab$tstar_sd), max(tab$tstar_sd), min(tab$tstar_sd^2), max(tab$tstar_sd^2))

say("")
say("== key cells (Reviewer 2) =============================================")
key <- tab[model %in% c("B08_3db_Imports_GDELT", "B17_3db_Exports_Phoenix",
                        "B20_4db_Exports_Phoenix"),
           .(model, beta, p_asymptotic_twoway, p_wcb_twoway, p_wcr_twoway,
             mcse, tstar_sd)]
print(key, digits = 6)

say("")
sayf("DONE m5_run_all.R (elapsed %.1f s)", elapsed)
r2_write_lines(LOG, file.path(OUT, "run_log.txt"))
