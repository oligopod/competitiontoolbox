#' Industry price changes by horizontal merger index
#'
#' Do larger upward pricing pressure (UPP) scores predict larger price
#' increases? Among simulated markets with outside shares up to 30 percent,
#' the median industry price increase rises from 0.13 percent in the lowest
#' UPP group to 12.46 percent in the highest. Each row summarizes one group
#' for the Indices view in the app. The boxplots pool different markets
#' and models, so the median need not describe an individual deal.
#'
#' @format A data frame with 2,652 rows and 10 variables.
#' \describe{
#'   \item{Cut_type}{Premerger firm count, postmerger Herfindahl-Hirschman
#'     Index (HHI), change in HHI (Delta HHI), upward pricing pressure (UPP),
#'     compensating marginal cost reduction (CMCR), or the historical
#'     screening measure Harm2nd (the archive's \code{harm_2ndcut}).}
#'   \item{Cut_value}{Exact number of firms for Firm Count. Other indices
#'     use bins on their own scales. A label such as \code{"[0,0.6)"}
#'     includes 0 and excludes 0.6.}
#'   \item{shareOutThresh}{Cumulative upper bound on the premerger outside
#'     share, in percent (20, 30, 40, 50, 60 or 70). A value of 30
#'     includes cases with outside shares at or below 30 percent.}
#'   \item{Supply}{Pooled, bertrand, cournot, auction, bargaining.}
#'   \item{Demand}{Pooled, log, logit, aids, ces, linear.}
#'   \item{high_wisk}{Upper whisker.}
#'   \item{low_wisk}{Lower whisker.}
#'   \item{pct25}{Lower hinge (approximately the first quartile).}
#'   \item{pct50}{Median.}
#'   \item{pct75}{Upper hinge (approximately the third quartile).}
#' }
#' @details The generation script keeps simulations flagged as valid
#'   antitrust markets and eligible for Hart-Scott-Rodino reporting in the
#'   historical study. It excludes cases without a bin for the selected
#'   index and calls \code{\link[grDevices]{boxplot.stats}} on the recorded
#'   price changes. Pooled rows combine supply and demand models.
#'   The original case-level inputs are unavailable to verify the
#'   construction and units of the Harm2nd measure.
#' @source Horizontal merger simulation archive
#'   \code{data-raw/results.RData}, summarized by \code{data-raw/ctdata.R}.
#' @references \insertRef{screen2019}{competitiontoolbox}
#' @seealso \code{\link{indicboxmktCnt}} for the historical counts,
#'   \code{\link{sumboxdata}} for distributions by outcome and model.
#' @examples
#' bins <- subset(indicboxdata,
#'        Cut_type == "UPP" & Supply == "Pooled" & shareOutThresh == 30,
#'        select = c(Cut_value, pct25, pct50, pct75))
#' # Order the intervals by their numerical lower limits.
#' lower <- as.numeric(sub(",.*", "", substring(as.character(bins$Cut_value), 2)))
#' bins <- bins[order(lower), ]
#' data.frame(uppGroup = bins$Cut_value, medianPriceChangePct = round(bins$pct50, 2),
#'            lowerHingePct = round(bins$pct25, 2), upperHingePct = round(bins$pct75, 2))
"indicboxdata"

#' Historical simulation counts by horizontal merger index
#'
#' These historical counts show how many simulations qualified for each
#' merger screen. Different screens can cover different markets.
#'
#' @format A data frame with 36 rows and 3 variables.
#' \describe{
#'   \item{Cut_type}{Firm Count, HHI, Delta HHI, UPP, CMCR, Harm2nd.
#'     See \code{\link{indicboxdata}} for their meanings.}
#'   \item{Cnt}{Number of cases with an index bin among the simulations
#'     flagged as valid antitrust markets and eligible for historical
#'     Hart-Scott-Rodino reporting.}
#'   \item{shareOutThresh}{Cumulative outside-share cutoff in percent
#'     (20, 30, 40, 50, 60 or 70).}
#' }
#' @details Counts are pooled over models. Each index requires an assigned
#'   bin, so it can use a different subset of the archived simulations.
#'   At the 30 percent outside-share cutoff, HHI has 12,863 fewer binned
#'   cases than UPP. The archived case-level values are unavailable, so
#'   the reason individual cases have no HHI bin cannot be determined
#'   from these data. A case can contribute to multiple indices.
#'   The archived counts excluded cases exactly at the outside-share cutoff,
#'   while the boxplots included them. The number of such cases is unknown.
#' @source Horizontal merger simulation archive
#'   \code{data-raw/results.RData}, summarized by \code{data-raw/ctdata.R}.
#' @references \insertRef{screen2019}{competitiontoolbox}
#' @seealso \code{\link{indicboxdata}} for the boxplot statistics,
#'   \code{\link{sumboxmktCnt}} for counts by outcome.
#' @examples
#' counts <- subset(indicboxmktCnt, shareOutThresh == 30)
#' setNames(counts$Cnt, counts$Cut_type)[c("UPP", "HHI")]
"indicboxmktCnt"


#' Horizontal merger outcome distributions by model
#'
#' How much do industry prices rise across simulated mergers? With
#' Bertrand competition and Logit demand, the median increase is 2.03
#' percent among markets with an outside share of 30 percent or less.
#' Each row supplies one boxplot in the app's Summary view for a model,
#' outcome and cutoff. Model comparisons may involve different markets.
#'
#' @format A data frame with 210 rows and 10 variables.
#' \describe{
#'   \item{Demand}{log, logit, aids, ces, linear.}
#'   \item{Model}{Supply and demand pair, for example \code{"bertrand:logit"}.}
#'   \item{Outcome}{Industry Price Change (%), Merging Party Price Change (%),
#'     Consumer Harm ($), Producer Benefit ($), Net Harm ($).}
#'   \item{Supply}{bertrand, cournot, auction, bargaining.}
#'   \item{high_wisk}{Upper whisker.}
#'   \item{low_wisk}{Lower whisker.}
#'   \item{pct25}{Lower hinge (approximately the first quartile).}
#'   \item{pct50}{Median.}
#'   \item{pct75}{Upper hinge (approximately the third quartile).}
#'   \item{shareOutThresh}{Cumulative upper bound on the premerger outside
#'     share, in percent (20, 30, 40, 50, 60 or 70).}
#' }
#' @details Price changes are percentages relative to premerger prices.
#'   Consumer harm and producer benefit use the study's simulation
#'   monetary units, labeled \code{$} in the archive. Net harm equals
#'   consumer harm minus producer benefit. The 2019 study sets the
#'   acquiring firm's revenues to 168.8 million US dollars to infer
#'   market size and reports welfare in millions of US dollars. The
#'   import preserves the archive's values. The original simulation
#'   inputs are unavailable to verify the exact scale of the packaged
#'   monetary series.
#'
#'   Each box uses cases with a recorded value and outside share at or below
#'   the cutoff. The Summary view draws on cases before the antitrust
#'   market and reporting filters applied by the Indices view.
#' @source Horizontal merger simulation archive
#'   \code{data-raw/results.RData}, summarized by \code{data-raw/ctdata.R}.
#' @references \insertRef{screen2019}{competitiontoolbox}
#' @seealso \code{\link{sumboxmktCnt}} for case counts,
#'   \code{\link{indicboxdata}} for price change distributions by index.
#' @examples
#' prices <- subset(sumboxdata, Outcome == "Industry Price Change (%)" &
#'                  shareOutThresh == 30)
#' data.frame(model = prices$Model, medianPriceChangePct = round(prices$pct50, 2),
#'            lowerHingePct = round(prices$pct25, 2), upperHingePct = round(prices$pct75, 2))
"sumboxdata"


#' Simulation counts by horizontal merger outcome
#'
#' These counts accompany the Summary view in the app and pool supply and
#' demand models. Compare adjacent rows for the same outcome to see how
#' relaxing the outside-share cutoff expands the sample. The count for
#' consumer harm rises from 67,866 to 141,109 when the cutoff rises from 20
#' to 30 percent. Adding two cumulative counts double-counts the cases
#' eligible at the lower cutoff.
#'
#' @format A data frame with 30 rows and 3 variables.
#' \describe{
#'   \item{Outcome}{Industry Price Change (%), Merging Party Price Change (%),
#'     Consumer Harm ($), Producer Benefit ($), Net Harm ($).}
#'   \item{Cnt}{Number of cases with a recorded value for the outcome.}
#'   \item{shareOutThresh}{Cumulative upper bound on the premerger outside
#'     share, in percent (20, 30, 40, 50, 60 or 70). A case can appear
#'     at multiple cutoffs or for multiple outcomes.}
#' }
#' @source Horizontal merger simulation archive
#'   \code{data-raw/results.RData}, summarized by \code{data-raw/ctdata.R}.
#' @references \insertRef{screen2019}{competitiontoolbox}
#' @seealso \code{\link{sumboxdata}} for outcome units and boxplot statistics,
#'   \code{\link{indicboxmktCnt}} for counts after index-specific filters.
#' @examples
#' harm <- subset(sumboxmktCnt, Outcome == "Consumer Harm ($)" &
#'                  shareOutThresh %in% c(20, 30))
#' harm <- harm[order(harm$shareOutThresh), ]
#' transform(harm, cases_added_at_30 = c(NA_integer_, diff(Cnt)))
"sumboxmktCnt"


#' Tariff outcome distributions by model
#'
#' If a tariff takes 20 percent of the buyer's price, how much do
#' industry prices rise?
#' With Logit demand, the median simulated increase is 3.62 percent under
#' Bertrand competition and 0.81 percent under monopolistic competition.
#' Each row summarizes one model, outcome and tariff rate. The models
#' may cover different markets, so the comparison cannot isolate the
#' effect of competition alone.
#'
#' @format A data frame with 162 rows and 10 variables
#' \describe{
#'   \item{Demand}{Linear, CES, Logit}
#'   \item{Model}{Cournot:Linear, Bertrand:CES, Bertrand:Logit, Auction2nd:Logit, Bargaining:Logit, Monopolistic Competition:CES, Monopolistic Competition:Logit}
#'   \item{Outcome}{Consumer Harm, Domestic Firm Benefit, Foreign Firm Harm, Industry Price Change, Net Domestic Harm, Net Total Harm, Domestic Firm Price Change, Foreign Firm Price Change}
#'   \item{Supply}{Cournot, Bertrand, Auction2nd, Bargaining, Monopolistic Competition}
#'   \item{high_wisk}{upper boxplot whisker}
#'   \item{low_wisk}{lower boxplot whisker}
#'   \item{pct25}{Lower hinge (approximately the first quartile)}
#'   \item{pct50}{Median}
#'   \item{pct75}{Upper hinge (approximately the third quartile)}
#'   \item{tariffThresh}{Exact post-tariff rate as a percentage of the
#'     buyer's price (10, 20 or 30).}
#' }
#' @source Historical tariff simulations from
#'   \code{moncombert/data/results.RData}, summarized by \code{data-raw/ctdata.R}.
#' @references \insertRef{tariffSummaryImport}{competitiontoolbox}
#' @details Price changes are percentages relative to pre-tariff prices.
#'   Welfare is in the original simulation's monetary units. The archive
#'   is unavailable to verify the currency and market-size normalization.
#'   The box statistics use \code{\link[grDevices]{boxplot.stats}}.
#' @seealso \code{\link{sumboxmktCnt_trade}} for case counts,
#'   \code{\link{sumboxdata}} for horizontal merger outcome distributions.
#' @examples
#' prices <- subset(sumboxdata_trade, Outcome == "Industry Price Change" &
#'                  tariffThresh == 20 & Demand == "Logit")
#' data.frame(model = prices$Model, medianPriceChangePct = round(prices$pct50, 2),
#'            lowerHingePct = round(prices$pct25, 2),
#'            upperHingePct = round(prices$pct75, 2))
"sumboxdata_trade"


#' Simulation counts by tariff rate and outcome
#'
#' These counts accompany Tariffs under Numerical Simulations in the app.
#' Each count pools models with a recorded outcome at one exact tariff rate.
#' Use it to read the coverage of a distribution at that rate. An outcome
#' can have a different count at another rate.
#'
#' @format A data frame with 24 rows and 3 variables
#' \describe{
#'   \item{Outcome}{Consumer Harm, Domestic Firm Benefit, Foreign Firm Harm, Industry Price Change, Net Domestic Harm, Net Total Harm, Domestic Firm Price Change, Foreign Firm Price Change}
#'   \item{Cnt}{number of simulated cases with a recorded outcome}
#'   \item{tariffThresh}{Exact post-tariff rate as a percentage of the
#'     buyer's price (10, 20 or 30).}
#' }
#' @source Historical tariff study summaries imported from
#'   \code{moncombert/data/results.RData} by \code{data-raw/ctdata.R}.
#' @references \insertRef{tariffSummaryImport}{competitiontoolbox}
#' @seealso \code{\link{sumboxdata_trade}} for outcome units and boxplot
#'   statistics, \code{\link{sumboxmktCnt}} for horizontal merger counts.
#' @examples
#' at_twenty <- subset(sumboxmktCnt_trade, tariffThresh == 20)
#' at_twenty[, c("Outcome", "Cnt")]
"sumboxmktCnt_trade"
