## Prepare the historical horizontal merger and tariff summary tables.

rm(list=ls())

library(devtools, quietly=TRUE)
library(dplyr,quietly = TRUE)
library(tidyr,quietly = TRUE)
library(ggplot2,quietly = TRUE)



source("data-raw/horizontal-summaries.R")

load("data-raw/results.RData")


indicdata <- ungroup(res_flat)%>% filter(isMarket & isHSR) %>% mutate_if(is.factor,factor) %>%
  select(supply,demand,shareOut,`Industry Price Change (%)` ,nFirms,#partyShare,upp,cmcr,harm_2nd,
         hhicut,hhideltacut,uppcut,cmcrcut,harm_2ndcut#,`Party Gap`
         )

indicdata <- gather(indicdata, key=Cut_type,value=Cut_value,contains("cut"),nFirms#,`Party Gap`
                    ) %>%
  mutate( Cut_type=ifelse(Cut_type == "hhicut","HHI",Cut_type),
          Cut_type=ifelse(Cut_type == "hhideltacut","Delta HHI",Cut_type),
          Cut_type=ifelse(Cut_type == "uppcut","UPP",Cut_type),
          Cut_type=ifelse(Cut_type == "cmcrcut","CMCR",Cut_type),
          Cut_type=ifelse(Cut_type == "harm_2ndcut","Harm2nd",Cut_type),
          Cut_type=ifelse(Cut_type == "nFirms","Firm Count",Cut_type)
  ) %>% filter(!is.na(Cut_value)) %>%
  rename( Supply=supply,Demand=demand)



shareOutThresholds <- seq.int(20L, 70L, by = 10L)
indicboxdataPooled <- do.call("rbind", lapply(shareOutThresholds, calcBoxStatsInd,
                                             indicdata = indicdata))
indicboxdataModel <- do.call("rbind", lapply(shareOutThresholds, calcBoxStatsInd,
                                            indicdata = indicdata, pooled = FALSE))
indicboxdata <- rbind(indicboxdataPooled,indicboxdataModel)
indicboxdata <- filter(indicboxdata,!is.na(Cut_value))

Cut_order <-unique(indicboxdata$Cut_value)

Cut_order <- Cut_order[order(as.numeric(gsub("\\[|,.*","",Cut_order,perl=TRUE)))]

indicboxdata <- ungroup(indicboxdata) %>%
  mutate(Cut_value=factor(Cut_value,levels=Cut_order))

indicboxmktCnt <- do.call("rbind", lapply(shareOutThresholds, calcBoxStatsInd,
                                        indicdata = indicdata, reportN = TRUE))

## summarize simulation outcomes
sumdata <- ungroup(res_flat) %>% select(supply,demand,`Industry Price Change (%)`,
                                        `Merging Party Price Change (%)`,`Consumer Harm ($)`, `Producer Benefit ($)`,
                                        `Difference ($)`,shareOut)   %>%
  rename(Supply=supply, Demand = demand,"Net Harm ($)" = `Difference ($)`)


sumdata <- gather(sumdata, Outcome, value, -Supply, -Demand, -shareOut,factor_key = TRUE)



sumboxdata <- do.call("rbind", lapply(shareOutThresholds, calcBoxStatsSum,
                                    sumdata = sumdata))
sumboxmktCnt <- do.call("rbind", lapply(shareOutThresholds, calcBoxStatsSum,
                                      sumdata = sumdata, reportN = TRUE))

ggplot(filter(indicboxdata,Cut_type=="UPP" & Supply == "Pooled" & shareOutThresh == 30),
       aes(x=Cut_value,ymin=low_wisk,lower=pct25,middle=pct50,upper=pct75,ymax=high_wisk))+geom_boxplot(stat = "identity")

ggplot(filter(sumboxdata,Outcome=="Consumer Harm ($)" & shareOutThresh == 30),
       aes(x=Model,ymin=low_wisk,lower=pct25,middle=pct50,upper=pct75,ymax=high_wisk))+geom_boxplot(stat = "identity")

load("../moncombert/data/results.RData")

## summarize simulation outcomes


calcBoxStatsSum_trade <- function(thresh=1,reportN=FALSE){

  if(reportN){


    res <-   filter(sumdata ,as.numeric(as.character(tariffPost)) == thresh & !is.na(value) ) %>% select(Supply,Demand,Outcome) %>%
      group_by(Outcome) %>% summarise(Cnt=n()) %>%
      mutate(
        tariffThresh = as.integer(thresh))

  }

  else{
    res <- filter(sumdata ,as.numeric(as.character(tariffPost))  == thresh & !is.na(value) ) %>% select(Supply,Demand,Outcome,value) %>%
      group_by(Supply,Demand,Outcome) %>%
      do(data.frame(bp_stat=c("low_wisk","pct25","pct50","pct75","high_wisk"),
                    bp_value=boxplot.stats(.$value )$stats)) %>%
      mutate(
        Model = interaction(Supply, Demand, sep = ":",drop = TRUE),
        tariffThresh = as.integer(thresh))%>% spread(key=bp_stat,value=bp_value)
  }



}
sumdata <- ungroup(res_flat) %>% select(supply,demand,
                                        `Domestic Firm Price Change (%)`,
                                        `Foreign Firm Price Change (%)`,
                                        `Industry Price Change (%)`,
                                        `Consumer Harm ($)`,
                                        `Domestic Firm Benefit ($)`,
                                        `Foreign Firm Harm ($)`,
                                        `Net Domestic Harm ($)`,
                                        `Net Total Harm ($)`, tariffPost)   %>%
  rename(Supply=supply, Demand = demand)


# The historical trade market summary supplies price changes in percent and
# welfare in simulation monetary units. Preserve both scales from res_flat
# (trade commit 6bc5ca097b9f4b7420aac83775ad695d27ad7c00).
sumdata <- gather(sumdata, Outcome, value, -Supply, -Demand, -tariffPost,
                  factor_key = TRUE) %>%
  mutate(Outcome = sub(" \\([%$]\\)$", "", Outcome))

sumboxdata_trade <- lapply(seq(10,30,10),calcBoxStatsSum_trade)
sumboxdata_trade <- do.call("rbind",sumboxdata_trade)
sumboxmktCnt_trade <-  do.call("rbind",lapply(seq(10,30,10),calcBoxStatsSum_trade,reportN=TRUE))

sumboxdata_trade$Model <- with(sumboxdata_trade,reorder(Model,
                                                        ifelse(Outcome=="Consumer Harm",-pct50,NA),min,na.rm=TRUE))

ggplot(filter(sumboxdata_trade,Outcome=="Consumer Harm" & tariffThresh == 30),
       aes(x=Model,ymin=low_wisk,lower=pct25,middle=pct50,upper=pct75,ymax=high_wisk))+geom_boxplot(stat = "identity")


usethis::use_data(sumboxdata, sumboxdata_trade,indicboxdata, sumboxmktCnt ,sumboxmktCnt_trade,indicboxmktCnt ,overwrite = TRUE)

