cmd_args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", cmd_args[grepl("^--file=", cmd_args)][1])
REPO_ROOT <- Sys.getenv("EVENTDB_REPO", unset = normalizePath(file.path(dirname(normalizePath(file_arg)), "..", "..")))
source(file.path(REPO_ROOT, "code/figures/00_theme_v12.R"))
suppressMessages({

})


COR_FILE <- file.path(REPO_ROOT, "data/figure_inputs", "country_level_correlations.csv")
EV_FILE <- file.path(REPO_ROOT, "data/figure_inputs", "criterion_events_original_712.csv")
OUT <- file.path(REPO_ROOT, "outputs/reproduction/figures")

cor_dt <- read_csv(COR_FILE, show_col_types = FALSE, locale = locale(encoding = "UTF-8")) %>%
  filter(Index_Type == "Aggregated", Algorithm == "Geometric Mean", pair == "GDELT_vs_ICEWS") %>%
  select(Partner, spearman) %>%
  arrange(desc(spearman))
stopifnot(nrow(cor_dt) == 25)
stopifnot(abs(cor_dt$spearman[cor_dt$Partner == "Japan"] - 0.633) < 0.005,
          abs(cor_dt$spearman[cor_dt$Partner == "Brazil"] - 0.031) < 0.005)

ev <- read_csv(EV_FILE, show_col_types = FALSE, locale = locale(encoding = "UTF-8")) %>%
  mutate(year = as.integer(substr(event_date, 1, 4))) %>%
  count(year)
stopifnot(sum(ev$n) == 712)

hm <- cor_dt %>%
  mutate(rank = row_number(),
         col = if_else(rank <= 13, 0, 1),
         row = if_else(rank <= 13, rank, rank - 13),
         x_tile = col * 2 + 1,
         x_name = col * 2 + 0.42,
         lab_col = if_else(spearman > 0.32, "white", COL_INK))

pa <- ggplot(hm, aes(y = -row)) +
  geom_tile(aes(x = x_tile, fill = spearman), colour = "white", linewidth = 0.8,
            width = 1.06, height = 0.96) +
  geom_text(aes(x = x_name, label = Partner), hjust = 1,
            family = "Arial", colour = COL_INK) +
  geom_text(aes(x = x_tile, label = sprintf("%.2f", spearman), colour = lab_col), family = "Arial", fontface = "bold", show.legend = FALSE) +
  scale_colour_identity() +
  scale_fill_gradient(low = SEQ_LOW, high = SEQ_HIGH,
                      name = "GDELT–ICEWS\nSpearman ρ", breaks = c(0, 0.2, 0.4, 0.6),
                      limits = c(0, 0.65)) +
  scale_x_continuous(limits = c(-0.55, 3.8), expand = c(0, 0)) +
  coord_cartesian(expand = FALSE) +
  labs(tag = "a") +
  theme_void(base_family = "Arial") +
  theme(legend.position = "right",
        legend.title = element_text(size = 9, colour = COL_INK, lineheight = 0.9),
        legend.text = element_text(size = 9, colour = COL_INK),
        legend.key.width = unit(3, "mm"), legend.key.height = unit(6, "mm"),
        plot.tag.position = c(0.005, 0.995),
        plot.margin = margin(2, 4, 2, 4))

anchors <- tibble(
  year = c(2002, 2008, 2013, 2018, 2020, 2025),
  lab  = c("2001-12 WTO\naccession", "Global\nfinancial crisis", "Belt & Road\nInitiative",
           "US–China\ntrade war", "COVID-19\npandemic", "Reciprocal\ntariffs"),
  hj  = c(0, 0.5, 0.5, 0.25, 0.75, 1),
  y_mult = c(1.13, 1.13, 1.13, 1.55, 1.13, 1.30))
maxn <- max(ev$n)

pb <- ggplot(ev, aes(year, n)) +
  geom_col(fill = COL_POS, width = 0.72, alpha = 0.88) +
  geom_segment(data = anchors, aes(x = year, xend = year, y = 0, yend = maxn * 1.02),
               linetype = "dashed", linewidth = 0.45, colour = COL_REF, inherit.aes = FALSE) +
  geom_text(data = anchors, aes(x = year, y = maxn * y_mult, label = lab, hjust = hj), lineheight = 0.9, colour = COL_INK, family = "Arial") +
  scale_x_continuous(breaks = seq(2002, 2025, by = 4), limits = c(2001, 2026),
                     expand = expansion(mult = c(0.01, 0.01))) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.42))) +
  labs(x = NULL, y = "Criterion events (n)", tag = "b") +
  theme_nature()

p <- pa / pb + plot_layout(heights = c(1.7, 1))
save_pub(p, file.path(OUT, "Figure1_v12"), 180, 180)
cat("fig01 done; QA passed (Japan 0.633, Brazil 0.031, n=25, events 712)\n")