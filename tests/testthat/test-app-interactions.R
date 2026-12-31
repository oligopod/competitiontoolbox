test_that("A: copied R code reproduces edited UI economics in a clean R process", {
  # The former evaluation environment inherited application objects. A snippet
  # could therefore pass while depending on Shiny state or stale default data.
  ct_load_core(include_templates = TRUE)
  directory <- tempfile("ct-standalone-"); dir.create(directory)
  on.exit(unlink(directory, recursive = TRUE), add = TRUE)
  ct_app_env$input <- list(calcElast = "market elasticity", enterElast = -1,
    calcElastTariffs = "market elasticity", enterElastTariffs = -1,
    calcElastQuota = "market elasticity", enterElastQuota = -1)
  ct_app_env$supply <- function() "Bertrand"
  ct_app_env$demand <- function() "logit"
  for (page in c("Horizontal", "Vertical", "Tariffs", "Quotas")) {
    data <- ct_default_inputs(page)
    data$Name[1L] <- "Product 'one'"
    if (page == "Horizontal") data[[grep("Cost Changes", names(data))]][1L] <- -.04
    if (page == "Vertical") {
      data <- ct_app_env$mergersInputs(10L, "Vertical", "Downstream")
      data$Name[1L] <- "Product 'one'"
    }
    if (page == "Tariffs") data[[grep("^New", names(data))]][1:2] <- .15
    if (page == "Quotas") data[[grep("^New", names(data))]][1:2] <- .8
    field <- switch(page, Horizontal = "values", Vertical = "valuesVertical",
                    Tariffs = "valuesTariffs", Quotas = "valuesQuota")
    ct_app_env[[field]] <- list(inputData = data)
    row <- ct_app_env$model_registry()
    row <- row[row$page == page & row$supply == "Bertrand" & row$demand_label == "logit", , drop = FALSE]
    expected <- suppressWarnings(ct_run_row(row, data))
    code <- if (page %in% c("Horizontal", "Vertical")) ct_app_env$mergersTemplateCode(page) else ct_app_env$tradeTemplateCode(page)
    object <- if (page == "Vertical") "simres_vert" else "simres"
    package <- row$upstream_package
    script <- file.path(directory, paste0(page, ".R"))
    result <- file.path(directory, paste0(page, ".rds"))
    writeLines(c(code, paste0("saveRDS(list(prices=", package, "::calcPrices(", object,
      ",pre=FALSE),shares=", package, "::calcShares(", object,
      ",pre=FALSE)),", encodeString(result, quote = '"'), ")")), script)
    log <- file.path(directory, paste0(page, ".log"))
    status <- system2(file.path(R.home("bin"), "Rscript"), c("--vanilla", shQuote(script)), stdout = log, stderr = log)
    expect_equal(status, 0L, info = paste(page, paste(readLines(log), collapse = "\n")))
    if (status != 0L) next
    actual <- readRDS(result)
    price <- getExportedValue(package, "calcPrices")
    shares <- getExportedValue(package, "calcShares")
    expect_equal(ct_unname_recursive(actual$prices), ct_unname_recursive(price(expected, pre = FALSE)), tolerance = 1e-7, info = page)
    expect_equal(ct_unname_recursive(actual$shares), ct_unname_recursive(shares(expected, pre = FALSE)), tolerance = 1e-7, info = page)
  }
})

test_that("A: actual Shiny session routes pages and recovers from invalid edited inputs", {
  # Static route tests miss reactive wiring, event buttons, page state and error
  # rendering. This exercises the actual server without claiming browser coverage.
  ct_require_stack()
  app_dir <- dirname(ct_app_file("server.R"))
  shiny::testServer(shiny::shinyAppDir(normalizePath(app_dir)), {
    edit_grid <- function(id, edited, change_payload = identity) {
      # Send the widget payload through the same conversion as a browser edit.
      widget <- rhandsontable::rhandsontable(edited)$x
      data <- lapply(seq_len(nrow(edited)), function(row) {
        lapply(unname(as.list(edited[row, ])), function(cell) {
          if (is.na(cell) || (is.numeric(cell) && is.infinite(cell))) NULL else cell
        })
      })
      payload <- list(data = data, changes = list(event = "afterChange"), params = widget)
      do.call(session$setInputs, setNames(list(change_payload(payload)), id))
    }
    session$setInputs(menu = "Horizontal", supply = "Bertrand", supplyTariffs = "Bertrand",
      supplyQuota = "Bertrand", supplyVertical = "Bertrand", demand1 = "logit",
      demandTariffs1 = "logit", demandQuota1 = "logit", demandVertical1 = "logit",
      calcElast = "market elasticity AND 1 or more margins", enterElast = -1,
      calcElastTariffs = "market elasticity AND 1 or more margins", enterElastTariffs = -1,
      calcElastQuota = "market elasticity AND 1 or more margins", enterElastQuota = -1,
      addRowsTariffs = 10L, addRowsQuota = 10L, addRowsVertical = 10L,
      mergerTypeVertical = "Upstream", simulate = 0L, simulateVertical = 0L,
      simulateTariffs = 0L, simulateQuota = 0L, inTabset = "respanel",
      inTabsetVertical = "respanelVertical", inTabsetTariffs = "respanelTariffs", inTabsetQuota = "respanelQuota")
    expect_null(values$sim)
    expect_null(values$msg)
    session$setInputs(simulate = 1L)
    expect_null(values$msg$error)
    expect_true(all(is.finite(antitrust::calcPrices(values$sim, pre = FALSE))))
    baseline <- antitrust::calcPrices(values$sim, pre = FALSE)
    session$setInputs(inTabset = "codepanel")
    saved <- output$results_code
    expect_match(saved, "antitrust::calibrate_model", fixed = TRUE)
    expect_silent(parse(text = saved))
    valid <- values$inputData
    invalid <- valid; invalid[[grep("^Prices", names(invalid))]][1L] <- -1
    values$inputData <- invalid
    session$flushReact()
    expect_identical(output$results_code, saved)
    session$setInputs(simulate = 2L)
    expect_null(values$code)
    expect_null(values$checks)
    expect_null(values$sim)
    expect_true(length(values$msg$error) > 0L)
    session$setInputs(inTabset = "msgpanel")
    expect_match(output$errors, "price", ignore.case = TRUE)
    values$inputData <- valid
    session$setInputs(simulate = 3L, enterElast = "")
    expect_null(values$sim)
    expect_match(output$errors, "finite negative market elasticity")
    session$setInputs(simulate = 4L, enterElast = -1)
    expect_null(values$msg$error)
    expect_equal(antitrust::calcPrices(values$sim, pre = FALSE), baseline)
    duplicate <- valid
    duplicate[["Post-merger\n Owner"]][2] <- " Firm1 "
    edit_grid("hot", duplicate)
    session$setInputs(simulate = 5L)
    expect_null(values$msg$error)
    expect_match(values$msg$warning, "same owner after trimming whitespace", all = FALSE)
    expect_equal(antitrust::calcPrices(values$sim, pre = FALSE), baseline)
    session$setInputs(menu = "Tariffs", simulateTariffs = 1L)
    expect_null(valuesTariffs$msg$error)
    expect_true(all(is.finite(trade::calcPrices(valuesTariffs$sim, pre = FALSE))))
    tariffs <- valuesTariffs$inputData
    missing_tariff <- tariffs
    missing_tariff[1L, grep("^New", names(tariffs))] <- NA_real_
    edit_grid("hotTariffs", missing_tariff)
    session$setInputs(simulateTariffs = 2L, inTabsetTariffs = "msgpanelTariffs")
    expect_null(valuesTariffs$sim)
    expect_match(output$errorsTariffs, "New tariff in row 1")
    edit_grid("hotTariffs", tariffs)
    session$setInputs(simulateTariffs = 3L)
    expect_null(valuesTariffs$msg$error)
    session$setInputs(menu = "Quotas", simulateQuota = 1L)
    expect_null(valuesQuota$msg$error)
    expect_true(all(is.finite(trade::calcPrices(valuesQuota$sim, pre = FALSE))))
    quota <- valuesQuota$inputData
    new_quota <- grep("^New", names(quota))
    quota[1, new_quota] <- 75
    quota[3, new_quota] <- NA_real_
    edit_grid("hotQuota", quota, function(payload) {
      payload$data[[1L]][[new_quota]] <- "75%"
      payload
    })
    session$setInputs(simulateQuota = 2L, inTabsetQuota = "msgpanelQuota")
    expect_null(valuesQuota$sim)
    expect_match(output$errorsQuota, "New quota in row 1")
    edit_grid("hotQuota", quota)
    expect_type(valuesQuota$inputData[[new_quota]], "double")
    session$setInputs(simulateQuota = 3L, inTabsetQuota = "respanelQuota")
    expect_null(valuesQuota$msg$error)
    expect_equal(model_result_inputs(valuesQuota$sim)$policyPost, c(75, .75, Inf, Inf))
    expect_equal(quota_output_caps(model_result_inputs(valuesQuota$sim))[["New output cap"]],
                 c(3000, 22.5, Inf, Inf))
    post_output <- ct_numeric(trade::calcQuantities(valuesQuota$sim, pre = FALSE))
    expect_lt(post_output[1L], 3000)
    expect_equal(post_output[2L], 22.5, tolerance = 1e-6)
    expect_match(output$quotaOutputCaps, "3000|3,000")
    quota[2L, new_quota] <- .000075
    edit_grid("hotQuota", quota)
    session$setInputs(simulateQuota = 4L)
    expect_null(valuesQuota$msg$error)
    expect_match(output$quotaOutputCaps, "0.00225", fixed = TRUE)
    expect_match(output$quotaOutputCaps, "3000|3,000")
    for (suffix in c("", "Tariffs", "Quota")) {
      state <- switch(paste0("page", suffix), page = values,
                      pageTariffs = valuesTariffs, pageQuota = valuesQuota)
      note_id <- paste0("overIDText", suffix)
      expect_match(output[[note_id]], "over-identified")
      edited <- state$inputData
      edited[-1L, grep("^Margins", names(edited))] <- NA_real_
      edit_grid(paste0("hot", suffix), edited)
      calc_id <- paste0("calcElast", suffix)
      do.call(session$setInputs, setNames(list("2 or more margins"), calc_id))
      expect_match(output[[note_id]], "over-identified")
    }
    session$setInputs(menu = "Vertical", simulateVertical = 1L)
    expect_null(valuesVertical$msg$error)
    expect_true(all(is.finite(unlist(vertical::calcPrices(valuesVertical$sim, pre = FALSE)))))
    expect_equal(antitrust::calcPrices(values$sim, pre = FALSE), baseline)
    # No-vignette development installs should present an explicit message;
    # complete builds should link the current Workflow rather than old Reference.
    expect_match(output$referenceATR$html, "Workflow|iframe")
    expect_match(output$referenceVertical$html, "linked-supply-chain-merger|iframe")
    expect_match(output$referenceTrade$html, "Reference|iframe")
    expect_match(output$equilibriumVertical, "stationarity")
    session$setInputs(saveComparison = 1L, saveComparisonVertical = 1L,
                      saveComparisonTariffs = 1L, saveComparisonQuota = 1L)
    expect_length(saved_runs(), 4L)
    tbl <- comparison_data_table()
    expect_equal(length(unique(tbl$object)), 4L)
    expect_true(all(is.na(tbl$delta[tbl$outcome == "price"])))
    session$setInputs(comparisonProducts = TRUE, comparisonReference = "initial")
    expect_true(all(comparison_data_table()$entity_type == "product"))
    session$setInputs(clearComparison = 1L)
    expect_length(saved_runs(), 0L)
    session$setInputs(mergerTypeVertical = "Downstream")
    session$setInputs(simulateVertical = 2L)
    expect_null(valuesVertical$msg$error)
    simulated <- model_result_inputs(valuesVertical$sim)
    expect_equal(simulated$ownerPostUp, c("U1", "U2", "U1", "U2"))
    expect_equal(simulated$ownerPostDown, rep("D1", 4))
    expect_equal(simulated$ownerPostUp, valuesVertical$inputData$ownerPostUp[1:4])
    valuesVertical$inputData$Name[1] <- "Edited"
    session$setInputs(menu = "Horizontal")
    session$setInputs(menu = "Vertical", addRowsVertical = 15L)
    expect_equal(nrow(valuesVertical$inputData), 15L)
    expect_identical(valuesVertical$inputData$Name[1], "Edited")
    session$setInputs(outcomeSumTariffs = "Industry Price Change", tariffThreshSum = 20L)
    expect_true(nzchar(output$plotSumTariffs$src))
    expect_match(output$capSumTariffs, "percentages of the pre-tariff baseline")
    expect_match(output$sumNumMergerTariffs$html, "simulations with a recorded outcome")
    session$setInputs(outcomeSumTariffs = "Consumer Harm")
    expect_true(nzchar(output$plotSumTariffs$src))
    expect_match(output$capSumTariffs, "simulation monetary units")
    # Both limits on the horizontal sliders must have stored observations.
    for (threshold in c(20L, 70L)) {
      session$setInputs(outcomeSumATR = "Industry Price Change (%)",
                        shareOutSumATR = threshold, shareOutIndATR = threshold,
                        indexIndATR = "HHI", pooledIndATR = "By Demand Model")
      expect_true(nzchar(output$plotIndATR$src))
      expect_true(nzchar(output$plotSumATR$src))
      expect_match(output$indicNumMergerATR$html, "[1-9]")
    }

    # The grid is live, but the units of a saved simulation must stay fixed.
    session$setInputs(menu = "Horizontal", supply = "2nd Score Auction",
      calcElast = "2 or more margins", demand4 = "logit (unknown elasticity)",
      auctionMarginUnits = "proportion")
    grid <- valid
    grid[4, 4] <- NA_real_
    edit_grid("hot", grid)
    session$setInputs(simulate = 6L)
    expect_null(values$sim)
    expect_match(values$msg$error, "positive price in the same row")
    grid[1:4, 4] <- NA_real_
    q <- .8 * c(.4, .3, .3, .3)
    grid[1:4, 6] <- -log1p(-q) / (.5 * q)
    edit_grid("hot", grid)
    session$setInputs(auctionMarginUnits = "level", simulate = 7L)
    expect_null(values$msg$error)
    expect_equal(unname(values$sim@slopes$alpha), -.5, tolerance = 1e-5)
    saved <- values$code
    session$setInputs(auctionMarginUnits = "proportion")
    expect_identical(values$code, saved)
    expect_identical(unique(model_result_inputs(values$sim)$auctionMarginUnits), "level")
  })
})

test_that("displayed R scripts replay the simulated market in clean R", {
  ct_load_core()
  # Fast checks cover all pages and conduct families, the homogeneous
  # Cournot matrix, and both elasticity settings. Weekly checks replay all rows.
  rows <- if (ct_extended_tier()) seq_len(nrow(ct_app_env$model_registry())) else {
    c(1L, 6L, 8L, 14L, 15L, 16L, 17L, 23L, 24L, 31L, 33L, 34L)
  }
  app_dir <- dirname(ct_app_file("server.R"))
  directory <- tempfile("ct-replay-")
  dir.create(directory)
  on.exit(unlink(directory, recursive = TRUE), add = TRUE)

  shiny::testServer(shiny::shinyAppDir(normalizePath(app_dir)), {
    session$setInputs(menu = "Horizontal", supply = "Bertrand", supplyTariffs = "Bertrand",
      supplyQuota = "Bertrand", supplyVertical = "Bertrand", demand1 = "logit",
      demandTariffs1 = "logit", demandQuota1 = "logit", demandVertical1 = "logit",
      calcElast = "market elasticity and 1 or more margins", enterElast = -1,
      calcElastTariffs = "market elasticity AND 1 or more margins", enterElastTariffs = -1,
      calcElastQuota = "market elasticity and 1 or more margins", enterElastQuota = -1,
      addRowsTariffs = 10L, addRowsQuota = 10L, addRowsVertical = 10L,
      mergerTypeVertical = "Upstream", simulate = 0L, simulateVertical = 0L,
      simulateTariffs = 0L, simulateQuota = 0L, inTabset = "respanel",
      inTabsetVertical = "respanelVertical", inTabsetTariffs = "respanelTariffs",
      inTabsetQuota = "respanelQuota")
    registry <- model_registry()
    for (i in rows) {
      row <- registry[i, ]
      page <- row$page
      suffix <- switch(page, Horizontal = "", Quotas = "Quota", page)
      state <- switch(page, Horizontal = values, Vertical = valuesVertical,
                      Tariffs = valuesTariffs, Quotas = valuesQuota)
      if (page == "Horizontal") {
        state$inputData[["Post-merger\n Owner"]][2L] <- " Firm1 "
      }
      if (page == "Quotas") {
        new_quota <- grep("^New", names(state$inputData))
        state$inputData[1L, new_quota] <- 75
        state$inputData[3L, new_quota] <- NA_real_
      }
      index <- switch(page,
        Horizontal = match(row$supply, c("Bertrand", "2nd Score Auction", "Cournot")),
        Vertical = match(row$supply, c("Bertrand", "2nd Score Auction")),
        Tariffs = match(row$supply, c("Bertrand", "Cournot", "Monopolistic Competition")),
        Quotas = 1L)
      if (page != "Vertical") index <- 2 * index - 1 + (row$calibration == "unknown")
      controls <- list(menu = page)
      controls[[paste0("supply", suffix)]] <- row$supply
      controls[[paste0("demand", suffix, index)]] <- row$demand_label
      if (page != "Vertical") {
        controls[[paste0("calcElast", suffix)]] <- if (row$calibration == "known") {
          "market elasticity and 1 or more margins"
        } else "2 or more margins"
      }
      controls[[paste0("simulate", suffix)]] <- i
      ct_with_seed(260911L, function() do.call(session$setInputs, controls))
      expect_null(state$msg$error, info = paste("row", i))
      if (is.null(state$sim)) next
      set_tab <- function(panel) {
        args <- setNames(list(paste0(panel, suffix)), paste0("inTabset", suffix))
        do.call(session$setInputs, args)
      }
      set_tab("respanel")
      expect_match(output[[paste0("results", suffix)]], "Price Change", info = paste("row", i))
      set_tab("detpanel")
      expect_match(output[[paste0("results_detailed", suffix)]], "Prod1", info = paste("row", i))
      set_tab("diagpanel")
      expect_match(output[[paste0("equilibrium", suffix)]], "status")
      expect_match(output[[paste0("results_diagnostics", suffix)]], "Change")
      set_tab("codepanel")
      program <- output[[paste0("results_code", suffix)]]
      expect_silent(parse(text = program))
      expect_match(program, "::calibrate_model", fixed = TRUE)
      expect_match(program, "::counterfactual(", fixed = TRUE)
      expect_match(program, "::checkEquilibrium(", fixed = TRUE)
      package <- row$upstream_package
      expected <- list(checks = equilibrium_checks(state$sim))
      if (page == "Quotas") expected$quota_caps <- quota_output_caps(model_result_inputs(state$sim))
      for (method in c("calcPrices", "calcShares", "calcMargins", "calcQuantities")) {
        getter <- getExportedValue(package, method)
        expected[[method]] <- lapply(c(TRUE, FALSE), function(pre) getter(state$sim, pre = pre))
      }
      saveRDS(expected, file.path(directory, paste0(i, ".rds")))
      writeLines(c("set.seed(260911L)", program,
        if (page == "Vertical") "simres <- simres_vert",
        sprintf("expected <- readRDS('%d.rds')", i),
        "stopifnot(isTRUE(all.equal(checks, expected$checks, tolerance = 1e-7)))",
        if (page == "Quotas") "stopifnot(isTRUE(all.equal(quota_caps, expected$quota_caps)))",
        "for (method in setdiff(names(expected), c('checks', 'quota_caps'))) {",
        sprintf("  getter <- getExportedValue('%s', method)", package),
        "  actual <- lapply(c(TRUE, FALSE), function(pre) getter(simres, pre = pre))",
        "  stopifnot(isTRUE(all.equal(actual, expected[[method]], tolerance = 1e-7)))",
        "}"), file.path(directory, paste0(i, ".R")))
    }
  })

  driver <- file.path(directory, "replay.R")
  writeLines(c(paste0("setwd(", encodeString(directory, quote = '"'), ")"),
    paste0("for (i in c(", paste(rows, collapse = ", "), ")) {"),
    "  message('Replaying row ', i)",
    "  sys.source(paste0(i, '.R'), envir = new.env(parent = globalenv()))",
    "}"), driver)
  log <- file.path(directory, "replay.log")
  status <- system2(file.path(R.home("bin"), "Rscript"),
                    c("--vanilla", shQuote(driver)), stdout = log, stderr = log)
  expect_equal(status, 0L, info = paste(tail(readLines(log), 25L), collapse = "\n"))
})
