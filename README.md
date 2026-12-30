# competitiontoolbox

Would a merger raise prices if it also lowered production costs? How much
of a tariff would buyers pay? `competitiontoolbox` lets you enter market
data, compare scenarios and export the R code behind each result.

The app covers horizontal and vertical mergers, tariffs and quotas.
The worked example below uses the locally installed app. The
[hosted app](https://daag.shinyapps.io/ct_shiny/) may run an earlier version.

## Installation

In a fresh session with R 4.1 or later, install the package and launch the app.

```r
install.packages("competitiontoolbox", repos = c(
  oligopod = "https://oligopod.r-universe.dev",
  CRAN = "https://cloud.r-project.org"
))
library(competitiontoolbox)
ct_shiny()
```

## Compare a merger with and without cost savings

Suppose Firm1 buys Firm2 and keeps both products. Can a 4% reduction in
the marginal cost of Firm1’s product prevent a price increase?

1. Open **Mergers > Horizontal**. Use the four products in the
   [worked example](vignettes/gui-to-r-merger.Rmd) with Logit demand,
   Bertrand competition and a market elasticity of −1. Keep cost changes
   at zero and click **Simulate**.
2. Inspect **Messages** and **Diagnostics**, then select **Save for comparison**.
3. Set **Post-merger Cost Changes (Proportion)** for Prod1 to `-.04`.
   Simulate and save again. Open **Compare**.

| Predicted change from premerger prices | Merger alone | With cost savings |
|:--|--:|--:|
| Prod1 | +7.26% | +5.16% |
| Prod2 | +10.19% | +11.01% |
| Industry price index | +5.79% | +5.05% |

The saving reduces the increase in the industry price index, which prices
each scenario’s postmerger basket at old and new prices. Prod2’s price
rises more. In this model the merged firm charges the same dollar markup
on both products. Lower costs on Prod1 expand their combined share and
increase that markup.

[Reproduce the comparison in R](vignettes/gui-to-r-merger.Rmd)

## Check and save your results

Compare fitted margins with your inputs. A skipped or unavailable
equilibrium check gives no verdict. **Download CSV** saves the comparison.
**R Code** reproduces the last successful simulation. After editing inputs,
run **Simulate** again before copying the script.

## Explore other markets

Under **Numerical Simulations**, compare stored distributions of merger
or tariff effects. For individual cases, try the [merger, trade and supply
network examples](https://oligopod.github.io/ioverse/case-studies.html).
Some require R functions outside the app.

[Horizontal mergers](https://oligopod.github.io/antitrust/articles/Workflow.html) · [Supply chains](https://oligopod.github.io/vertical/articles/linked-supply-chain-merger.html) · [Trade policy](https://oligopod.github.io/trade/articles/Reference.html)

[Release notes](NEWS.md) · [Report a bug](https://github.com/oligopod/competitiontoolbox/issues/new?template=bug_report.yml)
