# Reliability template. Run only after two independent forms are returned.
# Usage: Rscript reliability_analysis_template.R coder_A.csv coder_B.csv coordinator_only/Coding_Key_DO_NOT_GIVE_TO_CODERS.csv
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 3) stop("Supply coder A, coder B, and coordinator key CSV files")
a <- read.csv(args[1], check.names = FALSE, stringsAsFactors = FALSE)
b <- read.csv(args[2], check.names = FALSE, stringsAsFactors = FALSE)
k <- read.csv(args[3], check.names = FALSE, stringsAsFactors = FALSE)
stopifnot(nrow(a) == nrow(b), setequal(a$blind_event_id, b$blind_event_id))
a <- merge(a, b, by = "blind_event_id", suffixes = c("_A", "_B"))
a <- merge(a, k, by = "blind_event_id")
kappa <- function(x, y) {
  keep <- !is.na(x) & !is.na(y)
  x <- x[keep]; y <- y[keep]
  p0 <- mean(x == y)
  px <- prop.table(table(x)); py <- prop.table(table(y))
  labels <- union(names(px), names(py))
  pe <- sum(px[labels] * py[labels], na.rm = TRUE)
  (p0 - pe) / (1 - pe)
}
out <- data.frame(
  item = c("inclusion", "valence", "category"),
  agreement = c(mean(a$inclusion_major_bilateral_A == a$inclusion_major_bilateral_B, na.rm = TRUE),
                mean(a$valence_positive_negative_neutral_mixed_A == a$valence_positive_negative_neutral_mixed_B, na.rm = TRUE),
                mean(a$category_en_A == a$category_en_B, na.rm = TRUE)),
  cohen_kappa = c(kappa(a$inclusion_major_bilateral_A, a$inclusion_major_bilateral_B),
                  kappa(a$valence_positive_negative_neutral_mixed_A, a$valence_positive_negative_neutral_mixed_B),
                  kappa(a$category_en_A, a$category_en_B)))
print(out)
write.csv(out, "reliability_results.csv", row.names = FALSE)
