cmd_args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", cmd_args[grepl("^--file=", cmd_args)][1])
REPO_ROOT <- Sys.getenv("EVENTDB_REPO", unset = normalizePath(file.path(dirname(normalizePath(file_arg)), "..", "..")))
source(file.path(REPO_ROOT, "code/figures/00_theme_v12.R"))



qa_line <- function(...) cat("[QA]", paste(..., collapse = " "), "\n")
suppressMessages(library(data.table))
suppressMessages(library(patchwork))

OUT <- file.path(REPO_ROOT, "outputs/reproduction/figures")
dir.create(OUT, showWarning = FALSE, recursive = TRUE)

cat("[fig05-v12] start\n")

FSCAN_FILE <- file.path(REPO_ROOT, "data/figure_inputs", "B_freqscan.csv")
FWD_FILE <- file.path(REPO_ROOT, "data/figure_inputs", "D_forward.csv")
AR1_FILE <- file.path(REPO_ROOT, "data/figure_inputs", "A_AR1.csv")
if (!file.exists(FSCAN_FILE)) stop("[ERR] B_freqscan.csv 不存在")
if (!file.exists(FWD_FILE))   stop("[ERR] D_forward.csv 不存在")
if (!file.exists(AR1_FILE))   stop("[ERR] A_AR1.csv 不存在")

DBS <- c("GDELT", "ICEWS", "Phoenix", "Tsinghua")

fdt <- fread(FSCAN_FILE, encoding = "UTF-8")
fdt[, db := factor(db, levels = DBS)]
fdt[, sig := h0p < 0.05]

for (i in seq_len(nrow(fdt)))
  qa_line("Freqscan-fair", fdt$db[i], paste0("k=", fdt$k[i]),
          sprintf("cum=%.4f p=%.3f", fdt$cum[i], fdt$h0p[i]))
stopifnot(abs(fdt[db == "GDELT" & k == 1]$cum - 0.0127) < 0.0001)
stopifnot(abs(fdt[db == "GDELT" & k == 24]$cum - 0.0054) < 0.0001)
cat("[QA] Frequency scan 关键值闸门通过\n")

pa <- ggplot(fdt, aes(x = k, y = cum, color = db, group = db)) +
  geom_hline(yintercept = 0, linetype = "dashed", linewidth = 0.25, color = COL_REF) +
  annotate("rect", xmin = 0.8, xmax = 6.2, ymin = -Inf, ymax = Inf,
           fill = "#E3E3E3", alpha = 0.55, color = NA) +
  geom_line(linewidth = 0.8, position = position_dodge(width = 0.3)) +
  geom_point(size = 1.8, shape = 16, position = position_dodge(width = 0.3)) +
  annotate("text", x = 3.5, y = max(fdt$cum) * 1.16, label = "k ≤ 6", color = COL_INK, fontface = "plain") +
  scale_color_manual(values = DB_COLORS, name = NULL) +
  scale_x_continuous(breaks = unique(fdt$k), name = "Window length k (months)") +
  scale_y_continuous(name = "Cumulative coefficient",
                     expand = expansion(mult = c(0.08, 0.26))) +
  labs(tag = "a") +
  theme_nature() +
  theme(legend.position = "top",
        legend.key.size = unit(3, "mm"),
        legend.text = element_text(size = SZ_TICK),
        axis.text.x = element_text(size = SZ_TICK),
        axis.text.y = element_text(size = SZ_TICK),
        axis.title = element_text(size = SZ_AXIST),
        panel.grid = element_blank())

fwdt <- fread(FWD_FILE, encoding = "UTF-8")
fwdt[, sig := pv < 0.05]
fwdt[, ci_lo := Est - 1.96 * SE]
fwdt[, ci_hi := Est + 1.96 * SE]

for (i in seq_len(nrow(fwdt)))
  qa_line("Forward-fair", paste0("h=", fwdt$h[i]),
          sprintf("β=%.4f p=%.3f", fwdt$Est[i], fwdt$pv[i]))
stopifnot(abs(fwdt[h == -2]$Est - 0.0140) < 0.0001)
stopifnot(abs(fwdt[h == 0]$Est - 0.0127) < 0.0001)
cat("[QA] Forward effects 关键值闸门通过\n")

stopifnot(all(fwdt[h %in% c(-3, -2, -1)]$Est > 0))
stopifnot(all(fwdt[h %in% c(-3, -2, -1)]$pv < 0.05))
cat(sprintf("[QA] fig05-v12: lead coefficients positive & significant at h=-3..-1 (Est %.4f/%.4f/%.4f; p %.3f/%.3f/%.3f)\n",
            fwdt[h == -3]$Est, fwdt[h == -2]$Est, fwdt[h == -1]$Est,
            fwdt[h == -3]$pv, fwdt[h == -2]$pv, fwdt[h == -1]$pv))

pb <- ggplot(fwdt, aes(x = h, y = Est)) +
  geom_hline(yintercept = 0, linetype = "dashed", linewidth = 0.25, color = COL_REF) +
  geom_vline(xintercept = 0, linetype = "dotted", linewidth = 0.4, color = COL_REF) +
  annotate("rect", xmin = -3.5, xmax = -0.5, ymin = -Inf, ymax = Inf,
           fill = "#E3E3E3", alpha = 0.55, color = NA) +
  geom_ribbon(aes(ymin = ci_lo, ymax = ci_hi), fill = DB_COLORS["GDELT"], alpha = 0.10) +
  geom_line(color = DB_COLORS["GDELT"], linewidth = 0.7) +
  geom_point(aes(fill = sig, color = sig), size = 2.4, stroke = 0.5, shape = 21) +
  annotate("text", x = 3, y = max(fwdt$ci_hi) * 0.95, label = "Lagged associations", color = DB_COLORS["GDELT"], fontface = "plain") +
  geom_text(data = fwdt[sig == FALSE], aes(y = Est - 0.004), label = "n.s.", color = "grey45", family = "Arial") +
  scale_fill_manual(values = c("TRUE" = as.character(DB_COLORS["GDELT"]),
                               "FALSE" = "white"),
                    guide = "none") +
  scale_color_manual(values = c("TRUE" = as.character(DB_COLORS["GDELT"]),
                                "FALSE" = as.character(DB_COLORS["GDELT"])),
                     guide = "none") +
  scale_x_continuous(breaks = fwdt$h, name = "Horizon h (months)") +
  scale_y_continuous(name = "Coefficient") +
  labs(tag = "b", caption = "Individual leads: nominal p < 0.05\nJoint F(3,24)=2.3649, p=0.0962\nNo joint rejection at the 5% level") +
  theme_nature() +
  theme(axis.text.x = element_text(size = SZ_TICK),
        axis.text.y = element_text(size = SZ_TICK),
        axis.title = element_text(size = SZ_AXIST),
        panel.grid = element_blank())

adt <- fread(AR1_FILE, encoding = "UTF-8")
adt[, db := factor(db, levels = DBS)]
adt[, trade_label := factor(sub(".*-", "", label),
                            levels = c("Total", "Export", "Import"),
                            labels = c("Total trade", "Exports", "Imports"))]
adt[, ci_lo := cum - 1.96 * cum_se]
adt[, ci_hi := cum + 1.96 * cum_se]

for (i in seq_len(nrow(adt)))
  qa_line("AR1-fair", adt$db[i], adt$trade_label[i],
          sprintf("cum=%.4f se=%.4f h0=%.4f p=%.3f", adt$cum[i], adt$cum_se[i], adt$h0[i], adt$h0p[i]))
stopifnot(abs(adt[db == "GDELT" & grepl("AR-Total", label)]$cum - 0.0721) < 0.0001)
stopifnot(abs(adt[db == "GDELT" & grepl("AR-Total", label)]$h0 - 0.0103) < 0.0001)
cat("[QA] AR1 residual 关键值闸门通过\n")

adt[, y_label := paste(db, trade_label, sep = " | ")]
adt[, y_label := factor(y_label, levels = rev(unique(y_label[order(as.numeric(db), as.numeric(trade_label))])))]

pc <- ggplot(adt, aes(y = y_label, x = cum)) +
  geom_vline(xintercept = 0, linetype = "dashed", linewidth = 0.25, color = COL_REF) +
  geom_errorbar(aes(xmin = ci_lo, xmax = ci_hi, y = y_label, color = db),
                orientation = "y", width = 0.2,
                linewidth = 0.6, show.legend = FALSE) +
  geom_point(aes(color = db, fill = db), size = 2.0, stroke = 0.5, shape = 21,
             show.legend = FALSE) +
  geom_text(aes(x = ci_hi + 0.006, label = sprintf("%.3f", cum), color = db),
            hjust = 0, family = "Arial", show.legend = FALSE) +
  scale_color_manual(values = DB_COLORS) +
  scale_fill_manual(values = DB_COLORS) +
  scale_x_continuous(expand = expansion(mult = c(0.12, 0.35)),
                     name = "Cumulative coefficient (AR(1) residual)") +
  labs(y = NULL, tag = "c", caption = "Points: cumulative estimates; bars: 95% confidence intervals.") +
  theme_nature() +
  theme(axis.text.y = element_text(size = SZ_TICK, color = COL_INK),
        axis.text.x = element_text(size = SZ_TICK),
        axis.title = element_text(size = SZ_AXIST),
        panel.grid = element_blank())

fig <- (pa + pb) / pc + plot_layout(heights = c(1.0, 1.2))

save_pub(fig, file.path(OUT, "Figure5_v12"), 180, 190)
cat("[QA] fig05-v12: 3 panels (a freqscan / b lead-forward / c AR1); label replaced; 180x190mm 300dpi\n")
cat("done fig05_v12\n")