model_registry <- function() {
  known <- "known"
  unknown <- "unknown"
  none <- "none"

  data.frame(
    page = c(
      rep("Horizontal", 14),
      rep("Vertical", 2),
      rep("Tariffs", 16),
      rep("Quotas", 2)
    ),
    supply = c(
      rep("Bertrand", 6),
      rep("Cournot", 6),
      rep("2nd Score Auction", 2),
      "Bertrand", "2nd Score Auction",
      rep("Bertrand", 6),
      rep("Cournot", 6),
      rep("Monopolistic Competition", 4),
      rep("Bertrand", 2)
    ),
    demand_label = c(
      "logit", "ces", "aids",
      "logit (unknown elasticity)", "ces (unknown elasticity)", "aids (unknown elasticity)",
      "logit", "linear", "loglinear",
      "logit (unknown elasticity)", "linear (unknown elasticity)", "loglinear (unknown elasticity)",
      "logit", "logit (unknown elasticity)",
      "logit", "logit",
      "logit", "ces", "aids",
      "logit (unknown elasticity)", "ces (unknown elasticity)", "aids (unknown elasticity)",
      "logit", "linear", "loglinear",
      "logit (unknown elasticity)", "linear (unknown elasticity)", "loglinear (unknown elasticity)",
      "logit", "ces", "logit (unknown elasticity)", "ces (unknown elasticity)",
      "logit", "logit (unknown elasticity)"
    ),
    demand_id = c(
      "logit", "ces", "aids", "logit", "ces", "aids",
      "logit", "linear", "loglin", "logit", "linear", "loglin",
      "logit", "logit",
      "logit", "logit",
      "logit", "ces", "aids", "logit", "ces", "aids",
      "logit", "linear", "loglin", "logit", "linear", "loglin",
      "logit", "ces", "logit", "ces",
      "logit", "logit"
    ),
    calibration = c(
      rep(known, 3), rep(unknown, 3),
      rep(known, 3), rep(unknown, 3),
      known, unknown,
      none, none,
      rep(known, 3), rep(unknown, 3),
      rep(known, 3), rep(unknown, 3),
      rep(known, 2), rep(unknown, 2),
      known, unknown
    ),
    upstream_package = c(
      rep("antitrust", 14),
      rep("vertical", 2),
      rep("trade", 18)
    ),
    conduct = c(
      rep("bertrand", 6),
      rep("cournot", 6),
      rep("auction2nd", 2),
      rep("vertical_bargaining", 2),
      rep("bertrand", 6),
      rep("cournot", 6),
      rep("moncom", 4),
      rep("bertrand", 2)
    ),
    variant = c(
      "alm", "alm", "standard", "alm", "alm", "standard",
      "alm", "standard", "standard", "alm", "standard", "standard",
      "alm", "alm",
      "standard", "auction2nd",
      rep("standard", 6), "alm", rep("standard", 11)
    ),
    policy = c(
      rep(NA_character_, 16),
      rep("tariff", 16),
      rep("quota", 2)
    ),
    stringsAsFactors = FALSE
  )
}

model_demand_id <- function(demand_label) {
  demand_id <- gsub("\\s*\\(.*", "", demand_label, perl = TRUE)
  if (identical(demand_id, "loglinear")) "loglin" else demand_id
}

model_has_known_elasticity <- function(calc_elast) {
  grepl("elasticity", calc_elast, ignore.case = TRUE)
}

upstream_model_spec <- function(spec) {
  switch(
    spec$upstream_package,
    antitrust = antitrust::model_spec(
      demand = spec$demand_id,
      conduct = spec$conduct,
      variant = spec$variant
    ),
    trade = trade::model_spec(
      demand = spec$demand_id,
      conduct = spec$conduct,
      variant = spec$variant,
      policy = spec$policy
    ),
    vertical = vertical::model_spec(
      demand = spec$demand_id,
      conduct = spec$conduct,
      variant = spec$variant
    ),
    stop("Unsupported upstream package: ", spec$upstream_package, call. = FALSE)
  )
}

model_spec <- function(page, supply, demand) {
  registry <- model_registry()
  matches <- registry[
    registry$page == page &
      registry$supply == supply &
      registry$demand_label == demand,
    , drop = FALSE
  ]

  if (nrow(matches) != 1L) {
    stop(
      sprintf("Unsupported model combination: page=%s, supply=%s, demand=%s", page, supply, demand),
      call. = FALSE
    )
  }

  spec <- as.list(matches[1, , drop = FALSE])
  spec$upstream_spec <- upstream_model_spec(spec)
  spec
}

model_demand_choices <- function(page, supply, known_elasticity = TRUE) {
  registry <- model_registry()
  calibration <- if (isTRUE(known_elasticity)) "known" else "unknown"
  choices <- registry$demand_label[
    registry$page == page &
      registry$supply == supply &
      registry$calibration %in% c(calibration, "none")
  ]
  unique(choices)
}

model_result_spec <- function(sim) {
  spec <- attr(sim, "ct_model_spec", exact = TRUE)
  if (is.null(spec)) {
    stop("Result was not created by a competitiontoolbox model route.", call. = FALSE)
  }
  spec
}

model_result_inputs <- function(sim) {
  inputs <- attr(sim, "ct_model_inputs", exact = TRUE)
  if (is.null(inputs)) {
    stop("Result does not retain competitiontoolbox input metadata.", call. = FALSE)
  }
  inputs
}

model_is_cournot <- function(sim) {
  identical(model_result_spec(sim)$conduct, "cournot")
}

horizontal_report_state <- function(sim, pre) {
  baseline <- attr(sim, "equilibrium_baseline", exact = TRUE)
  if (isTRUE(pre) && !is.null(baseline)) baseline else sim
}

model_is_auction <- function(sim) {
  spec <- model_result_spec(sim)
  identical(spec$conduct, "auction2nd") || identical(spec$variant, "auction2nd")
}

model_is_vertical <- function(sim) {
  identical(model_result_spec(sim)$page, "Vertical")
}

model_uses_revenue_shares <- function(sim) {
  model_result_spec(sim)$demand_id %in% c("ces", "aids")
}

model_supports_no_purchase_share <- function(sim) {
  !model_is_cournot(sim)
}

model_supports_diversion <- function(sim) {
  !model_is_cournot(sim)
}

format_elasticity_table <- function(res, sim) {
  res <- as.matrix(res)
  if (model_is_cournot(sim) && ncol(res) == 1L) {
    colnames(res) <- "Elasticity"
  }
  res
}

input_number <- function(data, field, label, valid = is.finite,
                         requirement = "a finite number", required = TRUE) {
  values <- data[[field]]
  if (is.null(values)) values <- rep(NA_real_, nrow(data))
  text <- trimws(as.character(values), whitespace = "[\\h\\v]")
  blank <- is.na(text) | !nzchar(text)
  if (!is.numeric(values)) values <- suppressWarnings(as.numeric(text))
  bad <- which(ifelse(blank, rep_len(required, length(values)),
                      is.na(values) | !valid(values)))
  if (length(bad)) {
    stop(sprintf("Enter %s for %s in row %s.", requirement, label, rownames(data)[bad[1L]]),
         call. = FALSE)
  }
  values
}

normalize_model_owners <- function(data, columns, required = TRUE) {
  raw <- lapply(columns, function(column) as.character(data[[column]]))
  owners <- lapply(raw, trimws, whitespace = "[\\h\\v]")
  for (i in seq_along(columns)) {
    label <- gsub("\n ", " ", columns[i], fixed = TRUE)
    if (!length(owners[[i]]) && !required) next
    if (!length(owners[[i]])) stop("Add the ", label, " column.", call. = FALSE)
    missing <- which(is.na(owners[[i]]) | !nzchar(owners[[i]]))
    if (required && length(missing)) {
      stop("Enter ", label, " in row ", rownames(data)[missing[1L]], ".", call. = FALSE)
    }
    data[[columns[i]]] <- owners[[i]]
  }
  spellings <- unique(data.frame(raw = unlist(raw), owner = unlist(owners)))
  collisions <- unique(spellings$owner[duplicated(spellings$owner)])
  collisions <- collisions[!is.na(collisions) & nzchar(collisions)]
  if (required && length(collisions)) {
    warning("Different labels identify the same owner after trimming whitespace (",
            paste(collisions, collapse = ", "), "). Review the owner columns.", call. = FALSE)
  }
  data
}

normalize_model_inputs <- function(page, indata, spec = NULL, auctionMarginUnits = NULL) {
  filled <- Reduce(`|`, lapply(indata, function(column) {
    values <- trimws(as.character(column), whitespace = "[\\h\\v]")
    !is.na(values) & nzchar(values)
  }))
  if (!any(filled)) {
    stop("Enter at least one product in the input table.", call. = FALSE)
  }
  indata <- indata[filled, , drop = FALSE]

  nonnegative <- function(x) is.finite(x) & x >= 0
  positive_share <- function(x) is.finite(x) & x > 0 & x < 1

  if (page == "Vertical") {
    # Handsontable appends units to vertical margin headers on edit.
    names(indata) <- sub("^(marginsUp|marginsDown)\\s.*", "\\1", names(indata), perl = TRUE)
    indata <- normalize_model_owners(indata, c("ownerPreUp", "ownerPostUp", "ownerPreDown", "ownerPostDown"))
    indata$sharesDown <- input_number(indata, "sharesDown", "Downstream share",
                                      positive_share, "a share greater than 0 and less than 1")
    indata$pricesUp <- input_number(indata, "pricesUp", "Upstream price", nonnegative,
                                    "a finite non-negative price")
    indata$pricesDown <- input_number(indata, "pricesDown", "Downstream price", nonnegative,
                                      "a finite non-negative price")
    indata$marginsUp <- input_number(indata, "marginsUp", "Upstream margin",
      required = indata$ownerPreUp != indata$ownerPreDown)
    indata$marginsDown <- input_number(indata, "marginsDown", "Downstream margin", required = FALSE)
    if (all(is.na(indata$marginsDown))) stop("Enter at least one downstream margin.", call. = FALSE)
    return(indata)
  }

  cnames <- names(indata)
  cnames[grepl("^Prices", cnames, ignore.case = TRUE)] <- "Prices"
  cnames[grepl("^Margins", cnames, ignore.case = TRUE)] <- "Margins"
  cnames[grepl("Quantities|Revenues", cnames, ignore.case = TRUE)] <- "Output"
  cnames[grepl("Cost Changes", cnames, ignore.case = TRUE)] <- "mcDeltaInput"
  cnames[grepl("^Current.*(Tariff|Quota)", cnames, ignore.case = TRUE)] <- "policyPre"
  cnames[grepl("^New.*(Tariff|Quota)", cnames, ignore.case = TRUE)] <- "policyPost"
  names(indata) <- cnames

  indata$Output <- input_number(indata, "Output", "Quantities or revenues", nonnegative,
                                 "a finite non-negative number")
  if (!any(indata$Output > 0)) {
    stop("Enter at least one positive quantity or revenue.", call. = FALSE)
  }

  one_price <- (identical(spec$conduct, "cournot") && spec$demand_id %in% c("linear", "loglin")) ||
    (identical(spec$conduct, "moncom") && identical(spec$demand_id, "logit"))
  optional_prices <- identical(spec$demand_id, "aids") || identical(spec$conduct, "auction2nd")
  indata$Prices <- input_number(indata, "Prices", "Price", nonnegative,
                                 "a finite non-negative price",
                                 required = !is.null(spec) && !one_price && !optional_prices)
  if (one_price && all(is.na(indata$Prices))) {
    stop("Enter at least one price for this model.", call. = FALSE)
  }
  indata$Margins <- input_number(indata, "Margins", "Margin", required = FALSE)

  if (page == "Horizontal") {
    if (identical(spec$conduct, "auction2nd")) {
      if (is.null(auctionMarginUnits)) auctionMarginUnits <- "proportion"
      if (!identical(auctionMarginUnits, "proportion") && !identical(auctionMarginUnits, "level"))
        stop("Choose proportional or per-unit auction margins.", call. = FALSE)
      if (identical(spec$calibration, "known") && anyNA(indata$Prices))
        stop("Supply all auction prices when using a market elasticity.", call. = FALSE)
      if (auctionMarginUnits == "proportion" &&
          any(!is.na(indata$Margins) & (is.na(indata$Prices) | indata$Prices <= 0))) {
        stop("Each proportional margin requires a positive price in the same row. ",
             "Supply that price or clear the margin. For price-free estimation, enter dollar margins.",
             call. = FALSE)
      }
      if (auctionMarginUnits == "level" && !all(is.na(indata$Prices)) &&
          any(!is.na(indata$Margins) & (is.na(indata$Prices) | indata$Prices <= 0)))
        stop("Supply a positive price for each dollar margin or omit all prices.", call. = FALSE)
      indata$auctionMarginUnits <- auctionMarginUnits
    }
    indata$mcDelta <- input_number(indata, "mcDeltaInput", "Marginal cost change", required = FALSE)
    indata$mcDelta[is.na(indata$mcDelta)] <- 0
    owner_columns <- c("Pre-merger\n Owner", "Post-merger\n Owner")
  } else {
    owner_columns <- "Owner"
  }
  indata <- normalize_model_owners(indata, owner_columns, required = !identical(spec$conduct, "moncom"))

  if (page == "Tariffs") {
    tariff_rate <- function(x) is.finite(x) & x < 1
    tariff_units <- "a finite fraction below 1 (enter 0 for no tariff)"
    # Distinguish an omitted policy column from a blank cell in the input grid.
    indata$policyPre <- if ("policyPre" %in% names(indata)) {
      input_number(indata, "policyPre", "Current tariff", tariff_rate, tariff_units)
    } else rep(0, nrow(indata))
    indata$policyPost <- if ("policyPost" %in% names(indata)) {
      input_number(indata, "policyPost", "New tariff", tariff_rate, tariff_units)
    } else indata$policyPre
  }

  if (page == "Quotas") {
    quota <- function(x) x >= 0
    quota_units <- "a non-negative multiple of baseline output, Inf, or a blank"
    indata$policyPre <- input_number(indata, "policyPre", "Current quota", quota, quota_units,
                                     required = FALSE)
    indata$policyPost <- input_number(indata, "policyPost", "New quota", quota, quota_units,
                                      required = FALSE)
    indata$policyPre[is.na(indata$policyPre)] <- Inf
    indata$policyPost[is.na(indata$policyPost)] <- Inf
  }

  indata
}

run_model <- function(spec, data, params = list()) {
  if (identical(spec$calibration, "known")) {
    elasticity <- params$mktElast
    if (!is.numeric(elasticity) || length(elasticity) != 1L ||
        !is.finite(elasticity) || elasticity >= 0) {
      stop("Enter a finite negative market elasticity for this calibration.", call. = FALSE)
    }
  }
  data <- normalize_model_inputs(spec$page, data, spec, params$auctionMarginUnits)
  execution <- switch(
    spec$page,
    Horizontal = run_horizontal_model(spec, data, params),
    Vertical = run_vertical_model(spec, data, params),
    Tariffs = run_tariff_model(spec, data, params),
    Quotas = run_quota_model(spec, data, params),
    stop(sprintf("Unsupported page: %s", spec$page), call. = FALSE)
  )

  if (!is.list(execution) || is.null(execution$fit) || is.null(execution$result) ||
      length(execution$simulation_api) != 1L ||
      !nzchar(execution$simulation_api)) {
    stop(
      "A model route must return a fitted baseline, simulated result, and public execution API.",
      call. = FALSE
    )
  }

  result <- execution$result
  attr(result, "ct_model_spec") <- spec
  attr(result, "ct_model_inputs") <- data
  attr(result, "ct_fit") <- execution$fit
  attr(result, "ct_simulation_api") <- execution$simulation_api
  result
}

equilibrium_checks <- function(sim) {
  switch(model_result_spec(sim)$upstream_package,
    antitrust = antitrust::checkEquilibrium(sim),
    trade = trade::checkEquilibrium(sim),
    vertical = vertical::checkEquilibrium(sim)
  )
}

# Preserve numeric inputs and quote user-supplied labels as R data.
script_literal <- function(value) {
  if (is.data.frame(value)) {
    for (field in names(value)) {
      if (is.factor(value[[field]])) value[[field]] <- as.character(value[[field]])
    }
  }
  paste(capture.output(dput(value, control = c(
    "keepNA", "keepInteger", "niceNames", "showAttributes", "digits17"
  ))), collapse = "\n")
}
