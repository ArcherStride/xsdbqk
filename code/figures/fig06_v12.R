cmd_args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", cmd_args[grepl("^--file=", cmd_args)][1])
REPO_ROOT <- Sys.getenv("EVENTDB_REPO", unset = normalizePath(file.path(dirname(normalizePath(file_arg)), "..", "..")))
source(file.path(REPO_ROOT, "code/figures/00_theme_v12.R"))

suppressMessages(library(data.table))




F_S88 <- file.path(REPO_ROOT, "tables/current/Table_S6_8_events.csv")
F_S85 <- file.path(REPO_ROOT, "tables/current/Table_S6_5_case_enumeration.csv")
F_DIR <- file.path(REPO_ROOT, "data/figure_inputs", "direction_summary.csv")
OUT <- file.path(REPO_ROOT, "outputs/reproduction/figures")

cat("[fig06-v12] start\n")

read_sec <- function(path, header_line, n_rows) {
  ln <- readLines(path, encoding = "UTF-8")
  read.csv(textConnection(paste(ln[header_line + 0:n_rows], collapse = "\n")),
           stringsAsFactors = FALSE, check.names = FALSE)
}

s87a <- fread(file.path(REPO_ROOT, "tables/current/Table_S6_7a_between_within_rho.csv"), skip = 1)
s87b <- fread(file.path(REPO_ROOT, "tables/current/Table_S6_7b_within_fe.csv"), skip = 1)
wcb <- read.csv(file.path(REPO_ROOT, "tables/current/Table_S23_opinion_wcb.csv"), comment.char = "#")
pa_dt <- tibble(
  db      = factor(s87a$Database, levels = c("GDELT", "ICEWS", "Phoenix", "Tsinghua")),
  y       = 4:1,
  rho     = s87a$between_rho,
  lo      = s87a$CI_95_low,
  hi      = s87a$CI_95_high,
  beta    = s87b$beta,
  se      = s87b$SE,
  beta_lo = s87b$beta - 1.96 * s87b$SE,
  beta_hi = s87b$beta + 1.96 * s87b$SE,
  p_asym  = as.numeric(sub("^<", "", trimws(s87b$p))),
  p_wcb   = wcb$p_wcb[match(paste0("single_", tolower(as.character(s87b$Database))), wcb$model)],
  p_lab   = ifelse(p_wcb < 0.01, "**", ifelse(p_wcb < 0.05, "*", "")))

stopifnot(abs(pa_dt$rho[pa_dt$db == "GDELT"] - 0.132) < 1e-3,
          abs(pa_dt$lo[pa_dt$db == "GDELT"] - (-0.413)) < 1e-3,
          abs(pa_dt$hi[pa_dt$db == "GDELT"] - 0.589) < 1e-3,
          abs(pa_dt$beta[pa_dt$db == "GDELT"] - 0.240) < 1e-3,
          abs(as.numeric(s87b$p[1]) - 0.002) < 1e-3,
          all(pa_dt$lo < 0 & pa_dt$hi > 0),
          all(pa_dt$p_asym < 0.05),
          all(pa_dt$beta_lo > 0),
          identical(unname(pa_dt$p_lab), c("**", "**", "**", "")))
cat("[QA] fig06-v12: a=rho, b=beta, c=descriptive-contact-comparisons, d=cases; 4 panels; beta CI ok\n")
cat("[QA] fig06-v12 stars (*** p<0.001, ** p<0.01, * p<0.05): ",
    paste(sprintf("%s WCB p=%.3f -> %s", as.character(pa_dt$db), pa_dt$p_wcb, pa_dt$p_lab), collapse = "; "), "\n")
cat(sprintf("[QA] fig06-v12 beta: %s = %.3f [%.3f, %.3f] p=%.3f\n",
            pa_dt$db, pa_dt$beta, pa_dt$beta_lo, pa_dt$beta_hi, pa_dt$p_wcb))


pa1 <- ggplot(pa_dt) +
  geom_vline(xintercept = 0, linetype = "dashed", linewidth = 0.45, colour = COL_REF) +
  geom_errorbar(aes(xmin = lo, xmax = hi, y = y), orientation = "y",
                width = 0.16, linewidth = LW_CI, colour = "#777777") +
  geom_point(aes(x = rho, y = y), size = PT_MAIN, colour = "#777777") +
  geom_text(aes(x = rho, y = y - 0.28,
                label = ifelse(abs(rho) < 0.01, sprintf("%+.3f", rho), gsub("^-0\\.00$", "0.00", sprintf("%+.2f", rho)))), family = "Arial", colour = "#555555") +
  scale_y_continuous(breaks = 4:1, labels = DB_LABELS[levels(pa_dt$db)],
                     limits = c(0.45, 4.55), expand = c(0, 0)) +
  scale_x_continuous(limits = c(-0.78, 1.32), breaks = seq(-0.5, 1.0, 0.5),
                     expand = c(0, 0)) +
  labs(title = "Between-country association", x = "Spearman rho (95% CI)", y = NULL, tag = "a") +
  theme_nature() +
  theme(plot.title = element_text(size = SZ_PTITLE, face = "bold"),
        axis.text.y = element_text(face = "bold"))

pa2 <- ggplot(pa_dt) +
  geom_errorbar(aes(xmin = beta_lo, xmax = beta_hi, y = y), orientation = "y",
                width = 0.16, linewidth = LW_CI, colour = "#777777") +
  geom_point(aes(x = beta, y = y, colour = db), size = PT_MAIN) +
  geom_text(aes(x = beta, y = y + 0.26, label = paste0(sprintf("%.2f", beta), p_lab),
                colour = db), family = "Arial", fontface = "bold") +
  scale_colour_manual(values = DB_COLORS, guide = "none") +
  scale_y_continuous(breaks = 4:1, labels = DB_LABELS[levels(pa_dt$db)],
                     limits = c(0.45, 4.65), expand = c(0, 0)) +
  scale_x_continuous(limits = c(0.02, 0.40), breaks = seq(0.05, 0.35, 0.10),
                     expand = c(0, 0)) +
  labs(title = "Within-country opinion associations", x = "FE beta (95% CI from cluster-robust SE)", y = NULL, tag = "b",
       caption = "Stars: wild-cluster p; ** p<0.01, * p<0.05; Tsinghua p=0.070") +
  theme_nature() +
  theme(plot.title = element_text(size = SZ_PTITLE, face = "bold"),
        axis.text.y = element_text(face = "bold"))


dir_gdelt <- read_csv(F_DIR, show_col_types = FALSE) %>%
  filter(db == "GDELT")
stopifnot(nrow(dir_gdelt) == 4)
get_mean <- function(cat) dir_gdelt$mean[dir_gdelt$category_4 == cat]
left_b <- tibble(
  lab = c("Chinese outbound visit", "Partner inbound visit",
          "Third-party meeting", "Remote talk"),
  y   = 4:1,
  val = c(get_mean("Chinese outbound visit"), get_mean("Partner inbound visit"),
          get_mean("Third-party meeting"), get_mean("Remote talk")),
  sig = c(TRUE, TRUE, TRUE, FALSE))
s88b <- read_sec(F_S88, 6, 3)
right_b <- tibble(
  lab = c("State-head visit", "Gov-head visit", "Third-party contact"),
  y   = c(3.7, 2.7, 1.7),
  val = s88b$beta[match(c("state_head", "gov_head", "third_party"), s88b$Visit_level)],
  sig = c(TRUE, TRUE, FALSE))

stopifnot(abs(left_b$val[1] - 0.399) < 0.01, abs(left_b$val[2] - 0.369) < 0.01,
          abs(left_b$val[3] - 0.168) < 0.01,
          abs(right_b$val[2] - 0.277) < 0.01, abs(right_b$val[1] - 0.157) < 0.01)

left_b <- left_b %>% mutate(lab = factor(lab, levels = rev(lab)))
right_b <- right_b %>% mutate(lab = factor(lab, levels = rev(lab)))

pbl <- ggplot(left_b, aes(x = val, y = lab)) +
  geom_col(aes(fill = ifelse(sig, "sig", "ns")), width = 0.55, orientation = "y") +
  geom_vline(xintercept = 0, linewidth = 0.5, colour = COL_AXIS) +
  geom_text(aes(x = val + 0.015,
                label = paste0(sprintf("%.2f", val), ifelse(sig, "", " n.s.")),
                colour = ifelse(sig, "sig", "ns")),
            hjust = 0, family = "Arial", fontface = "bold", show.legend = FALSE) +
  scale_fill_manual(values = c(sig = unname(DB_COLORS["GDELT"]), ns = COL_NS), guide = "none") +
  scale_colour_manual(values = c(sig = unname(DB_COLORS["GDELT"]), ns = COL_NS), guide = "none") +
  scale_x_continuous(limits = c(0, 0.52), expand = c(0, 0)) +
  labs(title = "Leader contact: score shifts (GDELT)",
       x = "Mean score shift", y = NULL, tag = "c") +
  theme_nature() +
  theme(plot.title = element_text(size = 9, face = "bold",
                                  colour = unname(DB_COLORS["GDELT"])),
        axis.text.y = element_text(size = 9))

pbr <- ggplot(right_b, aes(x = val, y = lab)) +
  geom_col(aes(fill = ifelse(sig, "sig", "ns")), width = 0.55, orientation = "y") +
  geom_vline(xintercept = 0, linewidth = 0.5, colour = COL_AXIS) +
  geom_text(aes(x = ifelse(val >= 0, val + 0.015, 0.015),
                label = paste0(sprintf("%+.2f", val), ifelse(sig, "", " n.s.")),
                hjust = 0,
                colour = ifelse(sig, "sig", "ns")), family = "Arial", fontface = "bold", show.legend = FALSE) +
  scale_fill_manual(values = c(sig = COL_NEG, ns = COL_NS), guide = "none") +
  scale_colour_manual(values = c(sig = COL_NEG, ns = COL_NS), guide = "none") +
  scale_x_continuous(limits = c(-0.50, 0.52), expand = c(0, 0)) +
  labs(title = "Visitor rank and opinion (Pew)",
       x = "FE beta on favorability z", y = NULL) +
  theme_nature() +
  theme(plot.title = element_text(size = 9, face = "bold", colour = COL_NEG),
        axis.text.y = element_text(size = 9))

pb <- (pbl | pbr) + plot_layout(widths = c(1.12, 1)) +
  plot_annotation(caption = "Leader-contact comparisons are descriptive; visitor-rank estimates are conditional associations.\nGovernment-head p=0.002; state-head p=0.016; third-party p=0.120; no cross-category equality test.") &
  theme(plot.caption = element_text(size = 9, colour = "#666666", hjust = 0, family = "Arial"))

s85 <- read.csv(F_S85, comment.char = "#", check.names = FALSE) %>%
  filter(row_type == "event")
opinion <- fread(file.path(REPO_ROOT, "data/analysis/paired_panel_annual.csv"))[opinion_analysis == 1,
              .(country, year, z = favorable_z_170)]
s85 <- merge(s85, opinion[, .(country, year, pz_this = z)], by = c("country", "year"), all.x = TRUE)
s85 <- merge(s85, opinion[, .(country, prev_year = year, pz_prev = z)],
             by = c("country", "prev_year"), all.x = TRUE)
stopifnot(!anyNA(s85$pz_this), !anyNA(s85$pz_prev),
          max(abs((s85$pz_this - s85$pz_prev) - s85$delta_poll_z)) < 0.0011)
cases <- s85 %>%
  filter((country == "France" & year == 2008) |
         (country == "South Korea" & year == 2017) |
         (country == "Australia" & year == 2018)) %>%
  distinct(country, year, .keep_all = TRUE) %>%
  arrange(country)
stopifnot(nrow(cases) == 3)

qa <- function(cty, a, b) {
  r <- cases[cases$country == cty, ]
  stopifnot(abs(r$pz_prev - a) < 0.02, abs(r$pz_this - b) < 0.02)
}
qa("France", 1.695, -1.027); qa("South Korea", 0.964, -0.672); qa("Australia", 1.377, 0.392)

seg_dt <- cases %>% transmute(country, x0 = prev_year, y0 = pz_prev, x1 = year, y1 = pz_this)
lab_dt <- tibble(
  country = c("France", "South Korea", "Australia"),
  x = c(2008.5, 2013.8, 2018.4),
  y = c(0.70, 0.55, 1.85),
  hj = c(0, 1, 1),
  lab = c("France 2008", "South Korea 2017", "Australia 2018"))

pc <- ggplot(seg_dt) +
  geom_hline(yintercept = 0, linetype = "dashed", linewidth = 0.4, colour = COL_REF) +
  geom_segment(aes(x = x0, y = y0, xend = x1, yend = y1),
               linewidth = 0.8, colour = "#555555",
               arrow = arrow(length = unit(1.6, "mm"), type = "closed")) +
  geom_point(aes(x = x0, y = y0), size = PT_MAIN, shape = 21,
             fill = "white", colour = "#555555", stroke = 0.8) +
  geom_point(aes(x = x1, y = y1), size = PT_MAIN, colour = COL_NEG) +
  geom_text(aes(x = x0, y = y0, label = sprintf("%+.2f", y0)),
            hjust = 1.15, family = "Arial", colour = "#555555") +
  geom_text(aes(x = x1, y = y1, label = sprintf("%+.2f", y1)),
            hjust = -0.15, family = "Arial", fontface = "bold",
            colour = COL_NEG) +
  geom_text(data = lab_dt, aes(x = x, y = y, label = lab, hjust = hj), family = "Arial", colour = COL_INK) +
  scale_x_continuous(breaks = seq(2006, 2018, 2), limits = c(2004.6, 2019.4),
                     expand = c(0, 0)) +
  scale_y_continuous(limits = c(-1.45, 2.2), breaks = seq(-1, 2, 1), expand = c(0, 0)) +
  labs(x = NULL, y = "Favorability z", tag = "d",
       caption = "18/24 negative events declined (75.0%); 12/18 country-years declined (66.7%).\nLines connect observed years on the 170-observation favorability scale; no annual interpolation.") +
  theme_nature()

p <- (pa1 / pa2 / pb / pc) + plot_layout(heights = c(0.80, 0.85, 1.40, 1.0))
save_pub(p, file.path(OUT, "Figure6_v12"), 180, 240)
cat("[QA] fig06-v12: a=rho, b=beta, c=descriptive-contact-comparisons, d=cases; 4 panels; beta CI ok; 180x240mm 300dpi\n")
cat("fig06_v12 done; QA passed:",
    "a(GDELT \u03c1=+0.132[-0.413,+0.589], all between CIs cross 0),",
    "b(FE \u03b2=0.240[0.111,0.369] p=0.002; Tsinghua single-database WCB p=0.070),",
    "c(0.399/0.369/0.168 vs 0.277/0.157),",
    "d(France +1.695\u2192-1.027, Korea +0.964\u2192-0.672, Australia +1.377\u2192+0.392)\n")