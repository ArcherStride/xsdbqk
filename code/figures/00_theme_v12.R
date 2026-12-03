suppressPackageStartupMessages({
  library(ggplot2)
  library(patchwork)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(ggrepel)
})

DB_COLORS <- c(GDELT = "#2166AC", ICEWS = "#E69F00", Phoenix = "#7570B3", Tsinghua = "#CC79A7")
DB_LABELS <- c(GDELT = "GDELT", ICEWS = "ICEWS", Phoenix = "Phoenix", Tsinghua = "Tsinghua (expert)")
COL_NEG <- "#B2182B"
COL_POS <- "#2166AC"
COL_NEU <- "#999999"
COL_NS <- "#999999"
COL_REF <- "#666666"
COL_INK <- "#1A1A1A"
COL_AXIS <- "#333333"
COL_BAND <- "#F2F2F2"
SEQ_LOW <- "#F7FBFF"
SEQ_HIGH <- "#08306B"
DIV_NEG <- "#B2182B"
DIV_MID <- "#F7F7F7"
DIV_POS <- "#2166AC"
SZ_TAG <- 10
SZ_PTITLE <- 10
SZ_AXIST <- 9.5
SZ_TICK <- 9
SZ_ANNO <- 9
LW_CI <- 0.7
PT_MAIN <- 2.2
update_geom_defaults("text", list(size = 3.4, family = "Arial"))

theme_nature <- function(base_size = 10) {
  theme_classic(base_size = base_size, base_family = "Arial") +
    theme(
      axis.line = element_line(linewidth = 0.4, colour = COL_AXIS),
      axis.ticks = element_line(linewidth = 0.4, colour = COL_AXIS),
      axis.title = element_text(size = SZ_AXIST, colour = COL_INK),
      axis.text = element_text(size = SZ_TICK, colour = COL_INK),
      legend.position = "top",
      legend.direction = "horizontal",
      legend.title = element_text(size = SZ_TICK),
      legend.text = element_text(size = SZ_TICK, colour = COL_INK),
      legend.key.size = unit(4, "mm"),
      legend.key.spacing.x = unit(3, "mm"),
      legend.background = element_blank(),
      panel.grid = element_blank(),
      strip.background = element_blank(),
      strip.text = element_text(size = SZ_PTITLE, face = "bold", colour = COL_INK),
      plot.tag = element_blank(),
      plot.caption = element_text(size = 9, colour = "#555555", hjust = 0, family = "Arial"),
      plot.margin = margin(4, 5, 4, 5)
    )
}

theme_map <- function() {
  theme_void(base_size = 10, base_family = "Arial") +
    theme(legend.position = "right",
          legend.title = element_text(size = SZ_AXIST, colour = COL_INK),
          legend.text = element_text(size = SZ_TICK, colour = COL_INK),
          plot.tag = element_blank(),
          plot.margin = margin(3, 3, 3, 3))
}

save_pub <- function(p, stem, w_mm, h_mm) {
  p <- p & theme(plot.tag = element_blank())
  dir.create(dirname(stem), showWarnings = FALSE, recursive = TRUE)
  ggsave(paste0(stem, ".pdf"), p, width = w_mm, height = h_mm, units = "mm", device = cairo_pdf, bg = "white")
  ggsave(paste0(stem, ".svg"), p, width = w_mm, height = h_mm, units = "mm", bg = "white")
  ggsave(paste0(stem, ".tiff"), p, width = w_mm, height = h_mm, units = "mm",
         device = "tiff", dpi = 300, compression = "lzw", bg = "white")
  ggsave(paste0(stem, "_preview.png"), p, width = w_mm, height = h_mm, units = "mm",
         device = ragg::agg_png, dpi = 150, bg = "white")
  ggsave(paste0(stem, "_300.png"), p, width = w_mm, height = h_mm, units = "mm",
         device = ragg::agg_png, dpi = 300, bg = "white")
  invisible(stem)
}
