# Run from the package root with Rscript data-raw/check-horizontal-summaries.R.
# The original simulation archive is not needed.
suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
})
source("data-raw/horizontal-summaries.R")

for (thresh in seq.int(20L, 70L, by = 10L)) {
  cutoff <- thresh / 100
  cases <- data.frame(
    Supply = "bertrand", Demand = "logit", Cut_type = "UPP",
    Cut_value = c("[0,1)", "[0,1)", "[0,1)", NA, "[0,1)"),
    shareOut = c(cutoff - .01, cutoff, cutoff + .Machine$double.eps,
                 cutoff - .01, NA),
    value = c(2, 8, 100, NA, 100)
  )
  cases[["Industry Price Change (%)"]] <- cases$value
  cases$Outcome <- "Industry Price Change (%)"

  index_count <- calcBoxStatsInd(cases, thresh, reportN = TRUE)
  summary_count <- calcBoxStatsSum(cases, thresh, reportN = TRUE)
  stopifnot(index_count$Cnt == 2L, summary_count$Cnt == 2L,
            index_count$shareOutThresh == thresh,
            summary_count$shareOutThresh == thresh)

  for (box in list(calcBoxStatsInd(cases, thresh),
                   calcBoxStatsInd(cases, thresh, pooled = FALSE),
                   calcBoxStatsSum(cases, thresh))) {
    stopifnot(nrow(box) == 1L, box$shareOutThresh == thresh,
              box$low_wisk == 2, box$pct50 == 5, box$high_wisk == 8)
  }
}
