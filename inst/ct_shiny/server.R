
get_vignette_link <- function(topic, package) {
    path <- system.file("doc", paste0(topic, ".html"), package = package)
    if (!nzchar(path) || !file.exists(path)) return(NULL)
    # Serve documentation through this app. A localhost dynamic-help URL
    # points at the visitor's computer when Shiny runs on a remote server.
    prefix <- paste0("ct-doc-", package)
    shiny::addResourcePath(prefix, dirname(path))
    paste0(prefix, "/", basename(path))
}

reference_panel <- function(topic, package, id) {
    link <- get_vignette_link(topic, package = package)
    online <- switch(package,
        antitrust = "https://oligopod.github.io/antitrust/articles/Workflow.html",
        vertical = "https://oligopod.github.io/vertical/articles/linked-supply-chain-merger.html",
        trade = "https://oligopod.github.io/trade/articles/Reference.html",
        paste0("https://CRAN.R-project.org/package=", package))
    online_link <- shiny::tags$a(href = online, target = "_blank",
                                rel = "noopener noreferrer",
                                paste("Read", topic, "online"))
    if (is.null(link)) {
        return(shiny::tagList(
            shiny::helpText(paste("The", topic,
                "vignette is not included in the installed package. Read the online guide below.")),
            online_link))
    }
    shiny::tagList(
        shiny::tags$iframe(id = paste0(id, "-frame"), src = link, width = "100%", height = 768,
                           frameborder = 0, marginheight = 0),
        online_link)
}


## Load competitiontoolbox datasets
# Simulated outcome data
data("sumboxdata", package = "competitiontoolbox")
data("sumboxdata_trade", package = "competitiontoolbox")
data("indicboxdata", package = "competitiontoolbox")
# These stored summaries retain grouping metadata from data preparation.
# ggplot2 can plot the same rows without requiring dplyr at runtime.
sumboxdata <- as.data.frame(sumboxdata)
sumboxdata_trade <- as.data.frame(sumboxdata_trade)
# Simulation count data
data("sumboxmktCnt", package = "competitiontoolbox")
data("sumboxmktCnt_trade", package = "competitiontoolbox")
data("indicboxmktCnt", package = "competitiontoolbox")


## Run server-side Shiny program
shinyServer(function(input, output, session) {

    nPossProds <- 10  # Only allow 10 products by default

    msgCatcher <- function(expr){

      W <- NULL
      E <- NULL

      w.handler <- function(w){  # warning handler
          W <<- append(W,conditionMessage(w))
          invokeRestart("muffleWarning")
      }

      e.handler <- function(e){  # error handler
          E <<- append(E, conditionMessage(e))
          NULL
      }

      list(value = withCallingHandlers(tryCatch(expr, error = e.handler),
                                       warning = w.handler), warning = W, error = E)
    }


    ## Update calcElastTariffs radio button
    observe({
      if (input$supplyTariffs == "Bertrand") {
        updateRadioButtons(
          session,
          inputId = "calcElastTariffs",
          choices = c("market elasticity AND 1 or more margins",
                      "2 or more margins")
        )
      } else {
        updateRadioButtons(
          session,
          inputId = "calcElastTariffs",
          choices = c("market elasticity AND 1 or more margins",
                      "1 or more margins")
        )
      }
    })


    ##### Source Mergers and Trade functions #####
    ## Model registry
    source(paste0(getwd(), "/R/modelRegistry.R"), local = TRUE)

    ## Inputs
    source(paste0(getwd(), "/Inputs/mergersInputs.R"), local = TRUE)
    source(paste0(getwd(), "/Inputs/tradeInputs.R"), local = TRUE)
    source(paste0(getwd(), "/Inputs/reactiveInputs.R"), local = TRUE)

    ## Simulations
    source(paste0(getwd(), "/Simulations/mergersSims.R"), local = TRUE)
    source(paste0(getwd(), "/Simulations/tradeSims.R"), local = TRUE)

    ## Summary Tables
    source(paste0(getwd(), "/Summary/mergersSummary.R"), local = TRUE)
    source(paste0(getwd(), "/Summary/tradeMarketReport.R"), local = TRUE)

    ## No-purchase Shares
    source(paste0(getwd(), "/Details/mergersNoPurch.R"), local = TRUE)
    source(paste0(getwd(), "/Details/tradeNoPurch.R"), local = TRUE)

    ## Diagnostics Data
    source(paste0(getwd(), "/Diagnostics/mergersDiag.R"), local = TRUE)
    source(paste0(getwd(), "/Diagnostics/tradeDiag.R"), local = TRUE)
    ## Identification
    source(paste0(getwd(), "/Diagnostics/isOverID.R"), local = TRUE)

    ## Template Code
    source(paste0(getwd(), "/R/mergersTemplateCode.R"), local = TRUE)
    source(paste0(getwd(), "/R/tradeTemplateCode.R"), local = TRUE)


    # Each page owns its grid. Navigation leaves edits in place, and rendering
    # and simulation both read the selected vertical ownership preset.
    grid_state <- function(data) {
      reactiveValues(inputData = data, numeric_columns = which(vapply(data, is.numeric, logical(1))))
    }
    valuesQuota <- grid_state(tradeInputs(nPossProds, "Quotas"))
    valuesTariffs <- grid_state(tradeInputs(nPossProds, "Tariffs"))
    valuesVertical <- grid_state(mergersInputs(nPossProds, "Vertical"))
    values <- grid_state(mergersInputs(nPossProds, "Horizontal"))

    read_input_grid <- function(payload, state) {
      fields <- unlist(payload$params$rColHeaders)[state$numeric_columns]
      # hot_to_r otherwise converts malformed text in numeric cells to NA.
      payload$params$rColClasses[fields] <- "character"
      data <- hot_to_r(payload)
      for (field in fields) {
        tokens <- trimws(data[[field]], whitespace = "[\\h\\v]")
        blank <- is.na(tokens) | !nzchar(tokens)
        numbers <- suppressWarnings(as.numeric(tokens))
        if (all(blank | !is.na(numbers))) data[[field]] <- numbers
      }
      data
    }

    render_input_grid <- function(data, state) {
      rhandsontable(data, stretchH = "all", contextMenu = FALSE) %>%
        hot_col(col = seq_len(ncol(data)), valign = "htMiddle") %>%
        hot_col(col = state$numeric_columns, type = "numeric", format = "0.00", halign = "htCenter") %>%
        hot_cols(columnSorting = TRUE)
    }

    observeEvent(input$mergerTypeVertical, {
      valuesVertical$inputData <- mergersInputs(
        req(input$addRowsVertical), "Vertical", input$mergerTypeVertical
      )
    }, priority = 10)

    resize_grid <- function(state, rows) {
      data <- state$inputData
      if (rows != nrow(data)) {
        data <- data[seq_len(rows), , drop = FALSE]
        rownames(data) <- NULL
        state$inputData <- data
      }
    }
    observeEvent(input$addRowsVertical, resize_grid(valuesVertical, input$addRowsVertical))
    observeEvent(input$addRowsTariffs, resize_grid(valuesTariffs, input$addRowsTariffs))
    observeEvent(input$addRowsQuota, resize_grid(valuesQuota, input$addRowsQuota))
    observeEvent(input$hotTariffs, valuesTariffs$inputData <- read_input_grid(input$hotTariffs, valuesTariffs))
    observeEvent(input$hotQuota, valuesQuota$inputData <- read_input_grid(input$hotQuota, valuesQuota))
    observeEvent(input$hotVertical, valuesVertical$inputData <- read_input_grid(input$hotVertical, valuesVertical))
    observeEvent(input$hot, values$inputData <- read_input_grid(input$hot, values))

    # Keep the displayed code and results together until the next simulation.
    # In particular, edits to the live grid must not change a saved scenario.
    bind_simulation <- function(page, state, suffix = "") {
      force(page)
      force(state)
      button <- paste0("simulate", suffix)
      observeEvent(input[[button]], {
        req(identical(input$menu, page), input[[button]] > 0)
        state$code <- state$market <- state$checks <- state$details <- NULL
        run <- msgCatcher({
          spec <- model_spec(page, supply(), demand())
          run_model(spec, state$inputData, list(mktElast = elasticity(),
            combine = isTRUE(input$combineProducts), auctionMarginUnits = input$auctionMarginUnits))
        })
        state$sim <- run$value
        if (!is.null(run$value)) {
          # Keep a usable simulation if any optional report is unavailable.
          sim <- run$value
          report <- function(label, expr) {
            part <- msgCatcher(expr)
            if (length(part$error)) {
              part$warning <- c(part$warning, paste(label, "unavailable.", part$error))
            }
            run$warning <<- c(run$warning, part$warning)
            part$value
          }
          state$checks <- report("Equilibrium checks", equilibrium_checks(sim))
          state$market <- report("Market summary", switch(page,
            Horizontal = mergersSummary(sim),
            Vertical = {
              capture.output(market <- vertical::summary(sim, market = TRUE))
              as.data.frame(market)
            },
            tradeMarketReport(sim)
          ))
          if (page == "Horizontal") {
            state$details <- report("Product details", merger_details(sim))
          }
          data <- model_result_inputs(sim)
          state$code <- report("R code", if (page %in% c("Horizontal", "Vertical")) {
            mergersTemplateCode(page, data)
          } else {
            tradeTemplateCode(page, data)
          })
        }
        state$msg <- list(error = run$error, warning = unique(run$warning))
        panel <- if (length(run$error) || length(run$warning)) "msgpanel" else "respanel"
        updateTabsetPanel(session, inputId = paste0("inTabset", suffix),
                          selected = paste0(panel, suffix))
      }, ignoreInit = TRUE, priority = -1)
    }
    bind_simulation("Horizontal", values)
    bind_simulation("Vertical", valuesVertical, "Vertical")
    bind_simulation("Tariffs", valuesTariffs, "Tariffs")
    bind_simulation("Quotas", valuesQuota, "Quota")

    output$quotaOutputCaps <- renderTable({
      req(valuesQuota$sim, input$inTabsetQuota == "respanelQuota")
      caps <- quota_output_caps(model_result_inputs(valuesQuota$sim))
      caps[-1L] <- lapply(caps[-1L], function(x) trimws(formatC(x, digits = 8, format = "g")))
      caps
    }, align = "lrrr")

    saved_runs <- reactiveVal(list())
    observeEvent(input$clearComparison, saved_runs(list()))
    comparison_data_table <- reactive({
      runs <- saved_runs()
      validate(need(length(runs) > 0, "Save a simulation to see its predictions."))
      antitrust::compare(runs, market = !isTRUE(input$comparisonProducts),
        reference = if (identical(input$comparisonReference, "initial")) "initial" else "final")
    })
    output$comparisonTable <- renderTable({
      tab <- as.data.frame(comparison_data_table())
      tab[c("object", "model", "step", "tier", "entity_id", "outcome", "unit",
            "pre", "post", "delta", "pct", "reason")]
    }, digits = 4)
    output$exportComparison <- downloadHandler(
      filename = function() "comparison.csv",
      content = function(file) utils::write.csv(comparison_data_table(), file, row.names = FALSE)
    )

    bind_equilibrium <- function(state, suffix = "") {
      force(suffix)
      observeEvent(input[[paste0("saveComparison", suffix)]], {
        req(state$sim)
        run <- state$sim
        problem <- tryCatch({
          antitrust::compare(run, reference = "final")
          NULL
        }, error = conditionMessage)
        if (!is.null(problem)) {
          showNotification(problem, type = "error")
          return()
        }
        runs <- saved_runs()
        label <- paste(if (nzchar(suffix)) suffix else "Horizontal", length(runs) + 1L)
        runs[[label]] <- run
        saved_runs(runs)
        showNotification(paste("Saved", label, "in Compare"))
      })
      force(state)
      output[[paste0("equilibrium", suffix)]] <- renderTable({
        req(state$sim)
        checks <- state$checks
        validate(need(!is.null(checks) && nrow(checks) > 0, "Equilibrium checks unavailable."))
        for (field in c("value", "tolerance")) {
          x <- checks[[field]]
          checks[[field]] <- ifelse(is.na(x), "", formatC(x, digits = 4, format = "g"))
        }
        checks
      }, na = "")
    }
    bind_equilibrium(values)
    bind_equilibrium(valuesVertical, "Vertical")
    bind_equilibrium(valuesTariffs, "Tariffs")
    bind_equilibrium(valuesQuota, "Quota")

    ##### Source Output code for Mergers, Numerical Simulations, Trade objects #####
    ## Output
    source(paste0(getwd(), "/Output/mergersOutput.R"), local = TRUE)
    source(paste0(getwd(), "/Output/numericalSimsOutput.R"), local = TRUE)
    source(paste0(getwd(), "/Output/tradeOutput.R"), local = TRUE)


    ## Identify server as Internal, Local, or Public
    output$urlTextQuota <- output$urlTextTariffs <- output$urlTextVertical <- output$urlText <- renderText({

      thisurl <- session$clientData$url_hostname

      if (grepl("atrnet\\.gov", thisurl, perl=TRUE)) {
        res <- paste(h4(span("Internal Server",style="color:blue")))
      } else if (grepl("^127", thisurl, perl=TRUE)) {
        res <- paste(h4(span("Local Server",style="color:green")))
      } else {
        res <- paste(h4(span("Public Server",style="color:red")))
      }

      res
    })


    ## Output -antitrust- and -trade- documentation
    # antitrust
    output$referenceATR <-
      renderUI({
        reference_panel("Workflow", "antitrust", "referenceATR")
      })

    output$referenceVertical <- renderUI({
      reference_panel("linked-supply-chain-merger", "vertical", "referenceVertical")
    })

    # trade
    output$referenceTrade <-
        renderUI({
            reference_panel("Reference", "trade", "referenceTrade")
        })

})
