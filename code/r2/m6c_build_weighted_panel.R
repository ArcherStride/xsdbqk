# ===========================================================================
# m6c_build_weighted_panel.R -- 13/13-wave Pew-weighted China favourability
#
# Purpose
#   Recompute China favourability for ALL thirteen Pew waves used by the
#   170-country-year opinion panel, from the Pew .sav microdata and Pew's own
#   survey weights.  The first-round robustness table (Table S6-9) covered only
#   the eight waves already ingested (2008/2010/2012/2014/2016/2017/2018/2019);
#   this script adds the five remaining waves (2005 part1+part2, 2006, 2009,
#   2011, 2013) and harmonises all thirteen.
#
# Inputs (not redistributed -- Pew's terms do not allow it)
#   --sav <dir>/*.sav   the 14 official Pew Global Attitudes .sav files; the
#                       expected names are listed in FILES below.  The SHA-256
#                       of each official file is recorded in
#                       data/reference/official_pew_manifest.csv, so a reader
#                       who downloads the same waves can verify the inputs.
#   <data>/panel/paired_panel_annual.csv   170-row opinion panel (first-round
#                       public package file)
#
# Outputs (<--out>, default the current directory)
#   weighted_wave_country_year.csv   wave x country: n, unweighted %, weighted %,
#                                    2009 weight sensitivity, in_panel_170 flag
#   weighted_panel_170.csv           the 170-row panel with `favorable` replaced
#                                    by the weighted value and favorable_z_170
#                                    recomputed
#   build_log.txt
#
# Convention (verified against the published panel)
#   * China item = 4-point favourability question, top-2 box (very + somewhat)
#   * denominator = all respondents with a non-missing country, non-missing item,
#     non-missing positive weight -- i.e. "don't know"/"refused" (8/9) stay in the
#     denominator, exactly as in the published panel (the published `n_sample`
#     equals the number of substantive 1-4 answers, not this denominator).
#   * weighted share = sum(w * 1[fav in 1:2]) / sum(w)
#
# Run:  Rscript code/r2/m6c_build_weighted_panel.R --sav <dir> [--data D] [--out O]
# ===========================================================================
HERE <- (function() {
  cmd <- commandArgs(trailingOnly = FALSE)
  f <- sub("^--file=", "", cmd[grepl("^--file=", cmd)][1])
  if (length(f) == 0 || is.na(f)) normalizePath(getwd()) else dirname(normalizePath(f))
})()
source(file.path(HERE, "00_paths.R"))
ARGS <- r2_args()
r2_need_pkgs(c("haven", "data.table", "tidyselect"))
suppressPackageStartupMessages({
  library(haven); library(data.table); library(tidyselect)
})

DATA <- r2_data_dir(ARGS, required = "panel/paired_panel_annual.csv")
OUT  <- r2_out_dir(ARGS)
SAV_DIR <- r2_opt("sav", file.path(DATA, "sav"), ARGS)
PANEL <- file.path(DATA, "panel", "paired_panel_annual.csv")
if (!dir.exists(SAV_DIR)) {
  stop("no .sav directory: ", SAV_DIR,
       "\nPass --sav <dir>.  Pew microdata are not redistributed; download the",
       "\n13 waves listed in data/reference/official_pew_manifest.csv.", call. = FALSE)
}

LOG <- character()
say <- function(...) {
  line <- paste0(...)
  LOG <<- c(LOG, line)
  cat(line, "\n")
}
options(warn = 1)
say("=== m6c_build_weighted_panel.R ===")
for (l in r2_session_lines(DATA, PANEL)) say(l)
say("sav_dir: ", SAV_DIR)
say("out    : ", OUT)

# ---------------------------------------------------------------------------
# 1. Wave specifications
#    item / weight variable names follow the .sav dictionaries.
# ---------------------------------------------------------------------------
WAVES <- data.table(
  year = c(2005, 2006, 2008, 2009, 2010, 2011, 2012, 2013, 2014, 2016, 2017, 2018, 2019),
  wave_label = c("Pew_2005_22国", "Pew_2006_15国", "Pew_2008_24国", "Pew_2009春_25国",
                 "Pew_2010_22国", "Pew_2011_23国", "Pew_2012_21国", "Pew_2013_39国",
                 "Pew_2014_44国", "Pew_2016_19国", "Pew_2017_38国", "Pew_2018_27国",
                 "Pew_2019_34国"),
  item = c("Q5c", "Q2c_Fav_China", "Q10c", "Q11C", "Q7C", "Q3C", "Q8C", "Q9C",
           "Q15B", "Q10B", "fav_China", "fav_China", "FAV_CHINA"),
  wvar = c("weight", "weight", "weight", "WEIGHT", "WEIGHT", "WEIGHT", "WEIGHT",
           "WEIGHT", "weight", "weight", "weight", "weight", "weight")
)
FILES <- data.table(
  year = c(2005, 2005, 2006, 2008, 2009, 2010, 2011, 2012, 2013, 2014, 2016, 2017, 2018, 2019),
  part = c("part1", "part2", rep("single", 12)),
  file = c("Pew2005_part1_11country.sav", "Pew2005_part2_6country.sav",
           "Pew2006_15country.sav", "GAP_2008_Dataset_release.sav",
           "Pew2009_25country.sav", "pew2010.sav", "Pew2011_23country.sav",
           "pew2012.sav", "Pew2013_39country.sav", "pew2014.sav", "pew2016.sav",
           "pew2017.sav", "pew2018.sav",
           "Pew_Research_Center_Global_Attitudes_Spring_2019_Dataset_WEB.sav")
)

## Accept either naming convention: the mirror names used for the R2 build
## (above) or the official Pew names recorded in the manifest.  Files are
## looked up under the mirror name first and the official name second; the
## manifest is only read to build that mapping, no microdata are altered.
MANIFEST <- file.path(DATA, "reference", "official_pew_manifest.csv")
if (file.exists(MANIFEST)) {
  man <- fread(MANIFEST, encoding = "UTF-8")
  for (i in seq_len(nrow(FILES))) {
    if (file.exists(file.path(SAV_DIR, FILES$file[i]))) next
    cand <- man[wave == FILES$year[i]]
    if (nrow(cand) > 1L) {
      key <- if (FILES$part[i] == "part1") "11-COUNTRY" else "6-COUNTRY"
      cand <- cand[grepl(key, official_sav, fixed = TRUE)]
    }
    if (nrow(cand) == 1L && nzchar(trimws(cand$official_sav))) {
      set(FILES, i, "file", trimws(cand$official_sav))
    }
  }
}
FILES[, path := file.path(SAV_DIR, file)]
if (!all(file.exists(FILES$path))) {
  miss <- FILES$file[!file.exists(FILES$path)]
  stop("missing .sav file(s) in ", SAV_DIR, ": ", paste(miss, collapse = ", "),
       "\nEither the mirror names or the official Pew names in ",
       basename(MANIFEST), " are accepted.", call. = FALSE)
}

# ---------------------------------------------------------------------------
# 2. Country-name harmonisation
#    Reproduces the NAME_MAP used to build the 170-row panel: Pew writes
#    Britain / US / Great Britain / South Korea; the panel uses United Kingdom,
#    United States, South Korea.
# ---------------------------------------------------------------------------
norm_cty <- function(x) {
  x <- trimws(as.character(x))
  x <- gsub("[[:punct:]]+$", "", x)
  out <- x
  out[x %in% c("US", "U.S.", "U.S", "USA", "United States of America", "United States")] <- "United States"
  out[x %in% c("Britain", "Great Britain", "UK", "United Kingdom")] <- "United Kingdom"
  out[x %in% c("South Korea", "Korea", "Republic of Korea")] <- "South Korea"
  out[x %in% c("Russia", "Russian Federation")] <- "Russia"
  out
}

# ---------------------------------------------------------------------------
# 3. Read each wave at respondent level
# ---------------------------------------------------------------------------
read_one <- function(path, item, wvar, alt_wvars = character(0)) {
  hdr <- read_sav(path, n_max = 1)
  nms <- names(hdr)
  cvar <- grep("^country$|^COUNTRY$|^cntry$|^nation$", nms, ignore.case = TRUE, value = TRUE)[1]
  if (is.na(cvar)) stop("no country variable in ", path)
  if (!item %in% nms) stop("item ", item, " absent from ", basename(path))
  need <- intersect(c(cvar, item, wvar, alt_wvars), nms)
  x <- read_sav(path, col_select = all_of(need))
  rm(hdr); invisible(gc(FALSE))
  labs <- attr(x[[cvar]], "labels")
  if (is.null(labs)) stop("country variable has no value labels in ", basename(path))
  cv <- as.numeric(x[[cvar]])
  cty <- rep(NA_character_, length(cv))
  for (j in seq_along(labs)) cty[cv == labs[j]] <- names(labs)[j]
  dt <- data.table(cty = norm_cty(cty), fav = as.numeric(x[[item]]))
  for (wv in intersect(c(wvar, alt_wvars), nms)) {
    set(dt, j = paste0("w_", wv), value = as.numeric(x[[wv]]))
  }
  rm(x); invisible(gc(FALSE))
  dt
}

raw <- list()
for (i in seq_len(nrow(FILES))) {
  f <- FILES[i]
  alt <- if (f$year == 2009) c("WEIGHTLL", "COWEIGHT") else character(0)
  say(sprintf("[read] %-4d %-6s %-42s", f$year, f$part, basename(f$path)))
  d <- read_one(f$path, item = WAVES[year == f$year, item],
                wvar = WAVES[year == f$year, wvar], alt_wvars = alt)
  set(d, j = "year", value = f$year)
  set(d, j = "part", value = f$part)
  raw[[length(raw) + 1]] <- d
}
dt <- rbindlist(raw, fill = TRUE)
rm(raw); invisible(gc(FALSE))

# drop China itself and unusable rows
dt <- dt[!is.na(cty) & cty != "China" & !is.na(fav)]
say(sprintf("\nrespondent-level rows retained (excluding China): %d across %d waves",
            nrow(dt), uniqueN(dt$year)))

# ---------------------------------------------------------------------------
# 4. Per-wave weight column + shares
# ---------------------------------------------------------------------------
for (y in WAVES$year) {
  wv <- WAVES[year == y, wvar]
  set(dt, which(dt$year == y), "w", dt[[paste0("w_", wv)]][dt$year == y])
}
stopifnot(!anyNA(dt$w))

dt <- dt[!is.na(w) & w > 0]
say(sprintf("rows after weight>0 filter: %d", nrow(dt)))

agg <- dt[, .(
  n_all      = .N,
  n_valid    = sum(fav %in% 1:4),
  n_dk       = sum(fav %in% c(8, 9)),
  fav_unw    = 100 * mean(fav %in% 1:2),
  unfav_unw  = 100 * mean(fav %in% 3:4),
  fav_w      = 100 * sum(w[fav %in% 1:2]) / sum(w),
  unfav_w    = 100 * sum(w[fav %in% 3:4]) / sum(w)
), by = .(year, cty)]

# 2009 weight sensitivity
if ("w_WEIGHTLL" %in% names(dt) && "w_COWEIGHT" %in% names(dt)) {
  sens <- dt[year == 2009 & !is.na(w_WEIGHTLL) & w_WEIGHTLL > 0,
             .(fav_w_WEIGHTLL = 100 * sum(w_WEIGHTLL[fav %in% 1:2]) / sum(w_WEIGHTLL)), by = cty]
  agg <- merge(agg, sens, by = "cty", all.x = TRUE)
  sens2 <- dt[year == 2009 & !is.na(w_COWEIGHT) & w_COWEIGHT > 0,
              .(fav_w_COWEIGHT = 100 * sum(w_COWEIGHT[fav %in% 1:2]) / sum(w_COWEIGHT)), by = cty]
  agg <- merge(agg, sens2, by = "cty", all.x = TRUE)
}
agg <- merge(agg, WAVES[, .(year, wave_label, item, wvar)], by = "year", all.x = TRUE)
setnames(agg, "wvar", "weight_var", skip_absent = TRUE)

# one row per wave-country
stopifnot(!anyDuplicated(agg[, .(year, cty)]))

# ---------------------------------------------------------------------------
# 5. Match against the 170-row published panel
# ---------------------------------------------------------------------------
panel <- fread(PANEL, encoding = "UTF-8")[opinion_analysis == 1]
say(sprintf("\npanel: %d rows, %d countries, %d waves (%s)",
            nrow(panel), uniqueN(panel$country), uniqueN(panel$year),
            paste(sort(unique(panel$year)), collapse = ",")))

panel_c <- copy(panel)
setnames(panel_c, "country", "cty")
agg <- merge(agg, panel_c[, .(cty, year, in_panel = 1L)],
             by = c("cty", "year"), all.x = TRUE)
agg[is.na(in_panel), in_panel := 0L]
setorder(agg, year, cty)
agg[, source_file := NA_character_]
for (y in WAVES$year) {
  fs <- FILES[year == y, basename(path)]
  set(agg, which(agg$year == y), "source_file", paste(fs, collapse = "; "))
}

FINAL_COLS <- c("year", "wave_label", "cty", "n_all", "n_valid", "n_dk",
                "fav_unw", "unfav_unw", "fav_w", "unfav_w",
                "fav_w_WEIGHTLL", "fav_w_COWEIGHT",
                "item", "weight_var", "source_file", "in_panel")
for (cc in setdiff(FINAL_COLS, names(agg))) agg[, (cc) := NA]
setcolorder(agg, FINAL_COLS)
out_agg <- copy(agg)
setnames(out_agg, "cty", "country")

fwrite(out_agg, file.path(OUT, "weighted_wave_country_year.csv"))
say(sprintf("\nwrote weighted_wave_country_year.csv: %d wave-country rows (%d in panel)",
            nrow(out_agg), sum(out_agg$in_panel)))

# ---------------------------------------------------------------------------
# 6. Build the 170-row weighted panel
# ---------------------------------------------------------------------------
keep <- agg[in_panel == 1, .(country = cty, year, fav_w, unfav_w, n_all, n_valid)]
wp <- merge(panel, keep, by = c("country", "year"), all.x = TRUE)
stopifnot(nrow(wp) == 170, !anyNA(wp$fav_w), !anyNA(wp$unfav_w))

wp[, `:=`(
  favorable_unweighted   = favorable,
  unfavorable_unweighted = unfavorable,
  favorable              = fav_w,
  unfavorable            = unfav_w,
  favorable_z_170_unweighted = favorable_z_170,
  favorable_z_170        = as.numeric(scale(fav_w))   # z over the 170 rows
)]
wp[, c("fav_w", "unfav_w", "n_all", "n_valid") := NULL]

setcolorder(wp, c("country", "year", "indicator_type", "favorable", "unfavorable",
                  "n_sample", "source", "wave", "gdelt_mean", "gdelt_std",
                  "gdelt_n_months", "icews_mean", "icews_std", "icews_n_months",
                  "phoenix_mean", "phoenix_std", "phoenix_n_months",
                  "tsinghua_mean", "tsinghua_std", "tsinghua_n_months",
                  "polling_z", "polling_z_by_source", "opinion_analysis",
                  "favorable_z_170", "favorable_unweighted", "unfavorable_unweighted",
                  "favorable_z_170_unweighted"))
fwrite(wp, file.path(OUT, "weighted_panel_170.csv"))

say(sprintf("wrote weighted_panel_170.csv: %d rows, %d countries, %d waves",
            nrow(wp), uniqueN(wp$country), uniqueN(wp$year)))
say(sprintf("weighted z: mean=%.12f sd=%.12f (should be 0/1)",
            mean(wp$favorable_z_170), sd(wp$favorable_z_170)))

# ---------------------------------------------------------------------------
# 7. Summary diagnostics
# ---------------------------------------------------------------------------
say("\n--- country coverage by wave (panel countries present) ---")
cov <- wp[, .(n_panel = .N, unmatched = sum(is.na(favorable))), by = year]
print(cov)
say("\n--- weighted vs unweighted, all 170 rows ---")
say(sprintf("r = %.4f ; mean signed diff = %+.2f pp ; mean |diff| = %.2f ; max |diff| = %.2f",
            cor(wp$favorable, wp$favorable_unweighted),
            mean(wp$favorable - wp$favorable_unweighted),
            mean(abs(wp$favorable - wp$favorable_unweighted)),
            max(abs(wp$favorable - wp$favorable_unweighted))))
say("\n--- by wave ---")
print(wp[, .(n = .N, mean_unw = round(mean(favorable_unweighted), 2),
             mean_w = round(mean(favorable), 2),
             max_abs_diff = round(max(abs(favorable - favorable_unweighted)), 2)), by = year])

say("\n=== done ===")
r2_write_lines(LOG, file.path(OUT, "build_log.txt"))
