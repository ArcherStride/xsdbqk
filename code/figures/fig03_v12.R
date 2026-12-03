cmd_args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", cmd_args[grepl("^--file=", cmd_args)][1])
REPO_ROOT <- Sys.getenv("EVENTDB_REPO", unset = normalizePath(file.path(dirname(normalizePath(file_arg)), "..", "..")))
source(file.path(REPO_ROOT, "code/figures/00_theme_v12.R"))


library(data.table)



SANC_FILE <- file.path(REPO_ROOT, "data/figure_inputs", "event_import_changes.csv")
OUT <- file.path(REPO_ROOT, "outputs/reproduction/figures")

dbs <- c("GDELT", "ICEWS", "Phoenix", "Tsinghua")
spec_map <- c(GDELT = "GD-Total", ICEWS = "IW-Total", Phoenix = "PH-Total", Tsinghua = "TS-Total")
irf <- fread(file.path(REPO_ROOT, "data/analysis/lp/lp_irf_all.csv"), encoding = "UTF-8")
irf <- irf[spec %in% unname(spec_map) & trade %in% c("Trade_Total", "Trade_Exports", "Trade_Imports"),
           .(db, trade, h, Est, pv)]
cat("rows per db:\n"); print(irf[, .N, by = db])
stopifnot(length(unique(irf$db)) == 4)
irf[, `:=`(trade = factor(trade, levels = c("Trade_Total", "Trade_Exports", "Trade_Imports"),
                          labels = c("Total trade", "Exports", "Imports")),
           db = factor(db, levels = rev(dbs)),
           sig = pv < 0.05)]
gd <- irf[db == "GDELT" & trade == "Total trade" & h == 0]
stopifnot(abs(gd$Est - 0.0127) < 0.0005, abs(gd$pv - 0.026) < 0.005)

pa <- ggplot(irf, aes(h, db)) +
  geom_tile(aes(fill = Est), colour = "white", linewidth = 0.4) +
  geom_text(data = irf[sig == TRUE], aes(label = "*"), colour = COL_INK,
            family = "Arial", vjust = 0.65) +
  facet_grid(. ~ trade) +
  scale_fill_gradient2(low = DIV_NEG, mid = DIV_MID, high = DIV_POS, midpoint = 0,
                       limits = c(-0.022, 0.022), oob = scales::squish,
                       name = "Coefficient") +
  scale_x_continuous(breaks = 0:6) +
  labs(x = "Months after shock (h)", y = NULL, tag = "a") +
  theme_nature() +
  theme(legend.position = "bottom",
        legend.key.width = unit(8, "mm"), legend.key.height = unit(2.6, "mm"),
        legend.title = element_text(size = SZ_TICK),
        axis.text.y = element_text(face = "bold"),
        panel.spacing = unit(2.5, "mm"))

sanc <- fread(SANC_FILE, encoding = "UTF-8")
sanc_long <- rbind(
  sanc[, .(Country, t = "t = +1", pct = pct_change_1, dir = direction_1)],
  sanc[, .(Country, t = "t = +2", pct = pct_change_2, dir = direction_2)])
med <- sanc_long[, .(m = median(pct)), by = t]
n_up <- sanc_long[t == "t = +2", sum(dir == "Increase")]
stopifnot(nrow(sanc) == 22, n_up == 16)

country_order <- sanc[, .(m = median(pct_change_2)), by = Country][order(m)]$Country
sanc_long[, Country := factor(Country, levels = country_order)]

oob_dt <- sanc_long[pct > 0.55]

pb <- ggplot(sanc_long, aes(pct, Country)) +
  geom_vline(xintercept = 0, linetype = "dashed", linewidth = 0.45, colour = COL_REF) +
  geom_vline(data = med, aes(xintercept = m), linewidth = 0.8, colour = COL_INK,
             alpha = 0.55, show.legend = FALSE) +
  geom_point(aes(colour = dir), size = 1.8, alpha = 0.9) +
  geom_text(data = oob_dt, aes(x = 0.53, label = sprintf("(+%.0f%%)", pct * 100), colour = dir),
            hjust = 1, family = "Arial", show.legend = FALSE) +
  geom_text(data = med, aes(x = 0.53, y = -Inf, label = sprintf("Median %+.1f%%", m * 100)),
            vjust = -0.9, hjust = 1, family = "Arial", colour = COL_INK,
            alpha = 0.75, inherit.aes = FALSE) +
  facet_grid(t ~ .) +
  scale_colour_manual(values = c(Decrease = COL_NEG, Increase = COL_POS), name = NULL) +
  scale_x_continuous(limits = c(-0.45, 0.55), oob = scales::squish,
                     labels = scales::percent_format(accuracy = 1)) +
  labs(x = "Import change relative to t = −1", y = NULL, tag = "b") +
  theme_nature() +
  theme(legend.position = "top",
        axis.text.y = element_text(size = 9),
        strip.text = element_text(hjust = 0),
        panel.spacing = unit(1.5, "mm"))

p <- pa / pb + plot_layout(heights = c(1, 1.6))
save_pub(p, file.path(OUT, "Figure3_v12"), 180, 190)
cat("fig03 done; QA passed (GDELT h=0 0.0127/p=0.026; sanctions 22 events, 16/22 up at t=+2)\n")