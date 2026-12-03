cmd_args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", cmd_args[grepl("^--file=", cmd_args)][1])
REPO_ROOT <- Sys.getenv("EVENTDB_REPO", unset = normalizePath(file.path(dirname(normalizePath(file_arg)), "..", "..")))
source(file.path(REPO_ROOT, "code/figures/00_theme_v12.R"))

suppressMessages({

  library(stringr); library(lubridate)
})


FAIR_HIT <- file.path(REPO_ROOT, "data/figure_inputs", "hitrate_coop_conflict_fair_era.csv")
ES_DIR_FAIR <- file.path(REPO_ROOT, "data/figure_inputs")
M1_FAIR_QA <- file.path(REPO_ROOT, "data/figure_inputs", "m1_irf_significance.csv")
OUT <- file.path(REPO_ROOT, "outputs/reproduction/figures")
stopifnot(file.exists(FAIR_HIT), file.exists(M1_FAIR_QA), dir.exists(ES_DIR_FAIR))

cat("[fig02-v7] start\n")

h2 <- read_csv(FAIR_HIT, show_col_types = FALSE) %>%
  filter(regime == "fair", window == "W_strict") %>%
  transmute(category = recode(group, Conflict = "Conflict/Shock"),
            db, pct = n_hit / n_rows * 100, n_hits = n_hit, n_records = n_rows)

hit <- h2 %>%
  mutate(category = factor(category, levels = c("Cooperation", "Conflict/Shock")),
         db = factor(db, levels = names(DB_COLORS)))
stopifnot(nrow(hit) == 8, !any(is.na(hit$pct)))

qa_hit <- function(db0, cat0, v) {
  x <- hit$pct[hit$db == db0 & hit$category == cat0]
  stopifnot(abs(x - v) < 0.5)
  cat(sprintf("[QA] hitrate %s / %s = %.1f (期望 %.1f) OK\n", db0, cat0, x, v))
}
qa_hit("GDELT", "Cooperation", 66.7)
qa_hit("GDELT", "Conflict/Shock", 70.9)
qa_hit("ICEWS", "Cooperation", 62.1)
qa_hit("ICEWS", "Conflict/Shock", 71.9)
qa_hit("Phoenix", "Cooperation", 63.9)
qa_hit("Phoenix", "Conflict/Shock", 67.2)
qa_hit("Tsinghua", "Cooperation", 51.3)
qa_hit("Tsinghua", "Conflict/Shock", 75.8)

YOFF <- c(GDELT = 0.15, Phoenix = 0.07, ICEWS = -0.07, Tsinghua = -0.15)
hit <- hit %>% mutate(y = as.numeric(category) + YOFF[as.character(db)],
                      yl = as.numeric(category) + YOFF[as.character(db)] * 3.0)
seg_a <- hit %>% group_by(category) %>%
  summarise(xmin = min(pct), xmax = max(pct), y = as.numeric(category)[1], .groups = "drop")

pa <- ggplot(hit) +
  geom_segment(data = seg_a, aes(x = xmin, xend = xmax, y = y, yend = y),
               colour = "#D9D9D9", linewidth = 1.6, lineend = "round") +
  geom_point(aes(x = pct, y = y, colour = db), size = PT_MAIN) +
  geom_text(aes(x = pct, y = yl, label = sprintf("%.1f", pct), colour = db), family = "Arial", fontface = "bold", show.legend = FALSE) +
  scale_colour_manual(values = DB_COLORS, labels = DB_LABELS, name = NULL) +
  scale_y_continuous(breaks = 1:2, labels = c("Cooperation", "Conflict / Shock"),
                     limits = c(0.42, 2.5), expand = c(0, 0)) +
  scale_x_continuous(limits = c(47, 80), breaks = seq(50, 80, 10),
                     expand = expansion(mult = c(0.01, 0.01))) +
  labs(x = "Hit rate within strict window (%)", y = NULL, tag = "a",
       caption = "Record-level strict-window rates; baseline t = -3 to -1 months.\nn (cooperation/conflict): GDELT 168/110; ICEWS 140/96; Phoenix 108/58; Tsinghua 76/66.\nICEWS/Phoenix use fair-era records; these are subgroup rates, not the overall Table 1 rates.") +
  annotate("text", x = 79.5, y = 0.52, label = "Grey bar: range across four databases",
           hjust = 1, family = "Arial", colour = "#999999") +
  theme_nature() +
  theme(legend.position = "top",
        legend.text = element_text(size = SZ_TICK),
        axis.text.y = element_text(size = SZ_AXIST, face = "bold"),
        plot.caption = element_text(size = 9, colour = "#666666", hjust = 0,
                                    family = "Arial"))

ev <- read_csv(file.path(ES_DIR_FAIR, "events_712.csv"),
               show_col_types = FALSE, locale = locale(encoding = "UTF-8")) %>%
  filter(event_type_original != "leader_visit", impact %in% c("positive", "negative")) %>%
  mutate(event_date_ym = ymd(paste0(event_date, "-01")),
         event_id = paste(country_en, event_date, event_name, sep = "|"))

sc <- read_csv(file.path(ES_DIR_FAIR, "scores_v1_4DB_2019.csv"),
               show_col_types = FALSE, locale = locale(encoding = "UTF-8")) %>%
  mutate(month = ymd(month))

H <- c(0, 1, 3, 6, 12)
shocks <- list()
for (dbi in c("GDELT", "ICEWS", "Phoenix", "Tsinghua")) {
  d <- sc %>% filter(db == dbi) %>% select(country, month, value)
  for (i in seq_len(nrow(ev))) {
    e <- ev[i, ]; ed <- e$event_date_ym
    s <- d %>% filter(country == e$country_en) %>% arrange(month)
    if (nrow(s) == 0) next
    pre <- s %>% filter(month >= ed %m-% months(12), month <= ed %m-% months(7))
    if (nrow(pre) < 4) next
    bl <- mean(pre$value, na.rm = TRUE); if (is.na(bl)) next
    for (h in H) {
      post <- s %>% filter(month == ed %m+% months(h))
      if (nrow(post) > 0 && !is.na(post$value[1]))
        shocks[[length(shocks) + 1]] <- tibble(db = dbi, direction = e$impact, h = h,
                                               shock = post$value[1] - bl)
    }
  }
}
sh <- bind_rows(shocks)
cat(sprintf("[fair] 重算 event-h 观测：%d\n", nrow(sh)))

sig <- read_csv(M1_FAIR_QA, show_col_types = FALSE)
chk <- sh %>% group_by(db, direction, h) %>%
  summarise(mean_shock = mean(shock), .groups = "drop") %>%
  left_join(sig %>% select(db, direction, h, response), by = c("db", "direction", "h")) %>%
  mutate(diff = abs(mean_shock - response))
stopifnot(all(chk$diff < 0.01, na.rm = TRUE))
cat("[QA] M1-fair 重算与 11_M1 存档全部一致（容差 0.01）\n")

qa_irf <- function(db0, dir0, h0, v) {
  x <- sig$response[sig$db == db0 & sig$direction == dir0 & sig$h == h0]
  stopifnot(abs(x - v) < 0.05)
  cat(sprintf("[QA] IRF %s %s h=%d = %.2f (期望 %.2f) OK\n", db0, dir0, h0, x, v))
}
qa_irf("Phoenix", "negative", 0, -1.87)
qa_irf("Phoenix", "positive", 0, 0.43)

LAB_NEG <- "Negative events"; LAB_POS <- "Positive events"
irf <- sig %>%
  mutate(sigf = p_boot < 0.05,
         direction = factor(direction, levels = c("negative", "positive"),
                            labels = c(LAB_NEG, LAB_POS)),
         db = factor(db, levels = names(DB_COLORS), labels = DB_LABELS))

segs <- irf %>% arrange(db, direction, h) %>%
  group_by(db, direction) %>%
  mutate(h2 = lead(h), r2 = lead(response), sig2 = lead(sigf)) %>%
  filter(!is.na(h2)) %>% mutate(both_sig = sigf & sig2) %>% ungroup()

DIR_COLS <- setNames(c(COL_NEG, COL_POS), c(LAB_NEG, LAB_POS))

nlab <- sh %>% filter(h == 0) %>% group_by(db) %>%
  summarise(lab = sprintf("n = %d neg / %d pos",
                          sum(direction == "negative"), sum(direction == "positive")),
            .groups = "drop") %>%
  mutate(db = factor(db, levels = names(DB_COLORS), labels = DB_LABELS))
cat("[n] per facet:\n"); print(as.data.frame(nlab))

pb <- ggplot(irf, aes(x = h)) +
  geom_hline(yintercept = 0, linetype = "dashed", linewidth = 0.4, colour = COL_REF) +
  geom_text(data = nlab, aes(x = -Inf, y = -Inf, label = lab), hjust = -0.04, vjust = -0.9, family = "Arial", colour = "#777777", inherit.aes = FALSE) +
  geom_ribbon(aes(ymin = ci_lo, ymax = ci_hi, fill = direction, group = direction),
              alpha = 0.13, colour = NA) +
  geom_line(aes(y = response, colour = direction, group = direction),
            linetype = "dashed", linewidth = 0.4, alpha = 0.55) +
  geom_segment(data = segs %>% filter(both_sig),
               aes(x = h, xend = h2, y = response, yend = r2, colour = direction),
               linewidth = 0.8) +
  geom_point(aes(y = response, colour = direction, shape = sigf), size = 1.7, stroke = 0.7) +
  scale_colour_manual(values = DIR_COLS, name = NULL) +
  scale_fill_manual(values = DIR_COLS, name = NULL) +
  scale_shape_manual(values = c("TRUE" = 16, "FALSE" = 1), guide = "none") +
  scale_x_continuous(breaks = H, minor_breaks = NULL) +
  facet_wrap(~db, ncol = 4) +
  labs(x = "Months after event (h)", y = "Mean response (score units)", tag = "b") +
  theme_nature() +
  theme(legend.position = "top",
        axis.text = element_text(size = 9),
        strip.text = element_text(size = SZ_AXIST, face = "bold"))

p <- pa / pb + plot_layout(heights = c(1, 1.15))
save_pub(p, file.path(OUT, "Figure2_v12"), 180, 155)
cat("[QA] fig02-v7: Panel A record-level rates (GDELT 66.7/70.9; ICEWS 62.1/71.9; Phoenix 63.9/67.2; Tsinghua 51.3/75.8) + per-database n; Panel B unchanged; 180x130mm 300dpi\n")
cat("fig02_v7 done; QA passed (hitrate 66.7/70.9/62.1/71.9/63.9/67.2/51.3/75.8; IRF Phoenix -1.87/+0.43; M1-fair consistent)\n")