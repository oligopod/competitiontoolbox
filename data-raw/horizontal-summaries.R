# Both the plots and counts use the same inclusive outside-share cutoff.
# Cutoffs are supplied as integer percentages, matching the app's selector.
horizontal_cases <- function(data, thresh) {
  filter(data, shareOut <= thresh / 100)
}

calcBoxStatsInd <- function(indicdata, thresh, pooled = TRUE, reportN = FALSE) {
  data <- horizontal_cases(indicdata, thresh) %>%
    filter(!is.na(Cut_value))

  if (reportN) {
    return(data %>% count(Cut_type, name = "Cnt") %>%
             mutate(shareOutThresh = thresh))
  }

  if (pooled) {
    data <- mutate(data, Supply = "Pooled", Demand = "Pooled")
  }

  data %>% group_by(Supply, Demand, Cut_type, Cut_value) %>%
    do(data.frame(bp_stat = c("low_wisk", "pct25", "pct50", "pct75", "high_wisk"),
                  bp_value = boxplot.stats(.$`Industry Price Change (%)`)$stats)) %>%
    mutate(shareOutThresh = thresh) %>%
    spread(key = bp_stat, value = bp_value) %>%
    ungroup() %>%
    select(Cut_type, Cut_value, shareOutThresh, Supply, Demand, everything())
}

calcBoxStatsSum <- function(sumdata, thresh, reportN = FALSE) {
  data <- horizontal_cases(sumdata, thresh) %>%
    filter(!is.na(value))

  if (reportN) {
    return(data %>% count(Outcome, name = "Cnt") %>%
             mutate(shareOutThresh = thresh))
  }

  data %>% group_by(Supply, Demand, Outcome) %>%
    do(data.frame(bp_stat = c("low_wisk", "pct25", "pct50", "pct75", "high_wisk"),
                  bp_value = boxplot.stats(.$value)$stats)) %>%
    mutate(
      Model = interaction(Supply, Demand, sep = ":", drop = TRUE),
      Model = factor(Model, levels = c("cournot:log", "cournot:linear", "bertrand:aids",
                                      "bertrand:logit", "bertrand:ces", "auction:logit",
                                      "bargaining:logit")),
      shareOutThresh = thresh) %>%
    spread(key = bp_stat, value = bp_value)
}
