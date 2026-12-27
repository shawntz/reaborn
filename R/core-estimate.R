# Shared estimation and percentile bootstrap for bar, point and line plots.
# A fixed seed repeats R's draws. NumPy uses a different random generator.

# Resolve weights separately from scalar-recyclable plot roles. Figure-level
# plots also use this before dropping rows with missing facet values.
rb_weight_vector <- function(data, weights, n = nrow(data)) {
  if (is.null(weights)) {
    return(NULL)
  }
  if (is.character(weights) && length(weights) == 1L) {
    if (!weights %in% names(data)) {
      stop(sprintf("Unknown `weights` column '%s'.", weights), call. = FALSE)
    }
    weights <- data[[weights]]
  }
  if (!is.numeric(weights) || !is.null(dim(weights))) {
    stop("`weights` must be a numeric vector or numeric column.", call. = FALSE)
  }
  if (length(weights) != n || (is.data.frame(data) && n != nrow(data))) {
    stop(
      "`weights` length must match the number of observations.",
      call. = FALSE
    )
  }
  if (any(is.infinite(weights)) || any(weights < 0, na.rm = TRUE)) {
    stop("`weights` must be finite and non-negative or missing.", call. = FALSE)
  }
  # Avoid integer overflow in the products in weighted.mean().
  as.numeric(weights)
}

# Check options before splitting so empty and singleton groups cannot bypass
# validation. Weighted bootstrap samples individual rows, not clusters.
rb_check_weighted <- function(weights, estimator, errorbar, n_boot, units) {
  if (is.null(weights)) {
    return(invisible(NULL))
  }
  if (!is.null(units)) {
    stop("`weights` cannot be combined with `units`.", call. = FALSE)
  }
  if (!identical(estimator, "mean")) {
    stop("`weights` require `estimator = \"mean\"`.", call. = FALSE)
  }
  if (is.null(errorbar)) {
    return(invisible(NULL))
  }
  if (!identical(errorbar, "ci")) {
    if (
      !is.list(errorbar) ||
        length(errorbar) != 2L ||
        !identical(errorbar[[1]], "ci")
    ) {
      stop(
        "`weights` require `errorbar` to be NULL, \"ci\" or list(\"ci\", level).",
        call. = FALSE
      )
    }
    level <- errorbar[[2]]
    if (
      !is.numeric(level) ||
        length(level) != 1L ||
        !is.finite(level) ||
        level < 0 ||
        level > 100
    ) {
      stop("`errorbar` CI level must be between 0 and 100.", call. = FALSE)
    }
  }
  if (
    !is.numeric(n_boot) ||
      length(n_boot) != 1L ||
      !is.finite(n_boot) ||
      n_boot < 1 ||
      n_boot != floor(n_boot)
  ) {
    stop("`n_boot` must be a positive integer.", call. = FALSE)
  }
}

# Apply a named or callable estimator to a numeric vector.
rb_apply_estimator <- function(vals, estimator = "mean", weights = NULL) {
  if (!is.null(weights)) {
    return(stats::weighted.mean(vals, weights))
  }
  if (is.function(estimator)) {
    return(estimator(vals))
  }
  switch(
    estimator,
    mean = mean(vals, na.rm = TRUE),
    median = stats::median(vals, na.rm = TRUE),
    sum = sum(vals, na.rm = TRUE),
    sd = stats::sd(vals, na.rm = TRUE),
    std = stats::sd(vals, na.rm = TRUE),
    min = min(vals, na.rm = TRUE),
    max = max(vals, na.rm = TRUE),
    count = length(vals),
    stop(sprintf("Unknown estimator '%s'", estimator))
  )
}

# Normalize the `errorbar` argument to list(method, level). Mirrors seaborn's
# _validate_errorbar_arg: "ci"/"pi" default to level 95, "se"/"sd" to 1.
rb_parse_errorbar <- function(errorbar = list("ci", 95)) {
  if (is.null(errorbar)) {
    return(list(method = NULL, level = NULL))
  }
  if (is.function(errorbar)) {
    return(list(method = errorbar, level = NULL))
  }
  if (is.character(errorbar) && length(errorbar) == 1L) {
    method <- errorbar
    level <- if (method %in% c("ci", "pi")) 95 else 1
    return(list(method = method, level = level))
  }
  # tuple/list like list("ci", 95) or c("ci", "95")
  method <- errorbar[[1]]
  level <- as.numeric(errorbar[[2]])
  list(method = method, level = level)
}

# Percentile interval of a given width (e.g. 95 -> [2.5, 97.5] percentiles).
rb_percentile_interval <- function(data, width) {
  edge <- (100 - width) / 2
  stats::quantile(data, c(edge, 100 - edge) / 100, na.rm = TRUE, names = FALSE)
}

# Bootstrap an estimator over a vector. Returns the bootstrap distribution.
rb_bootstrap <- function(
  vals,
  estimator = "mean",
  n_boot = 1000,
  seed = NULL,
  weights = NULL
) {
  if (!is.null(seed)) {
    set.seed(seed)
  }
  n <- length(vals)
  if (n == 0) {
    return(rep(NA_real_, n_boot))
  }
  vapply(
    seq_len(n_boot),
    function(i) {
      # Resample rows uniformly, including zero-weight observations. An
      # all-zero draw gives NaN, omitted by the percentile calculation.
      idx <- sample.int(n, n, replace = TRUE)
      rb_apply_estimator(vals[idx], estimator, weights[idx])
    },
    numeric(1)
  )
}

# Aggregate a numeric vector into (estimate, min, max). Mirrors
# EstimateAggregator.__call__.
rb_estimate_aggregator <- function(
  vals,
  estimator = "mean",
  errorbar = list("ci", 95),
  n_boot = 1000,
  seed = NULL,
  weights = NULL
) {
  if (is.null(weights)) {
    vals <- vals[!is.na(vals)]
  } else if (sum(weights) == 0) {
    stop("`weights` must have a positive total in each group.", call. = FALSE)
  }
  est <- rb_apply_estimator(vals, estimator, weights)
  eb <- rb_parse_errorbar(errorbar)
  if (is.null(eb$method) || length(vals) <= 1L) {
    return(c(estimate = est, ymin = NA_real_, ymax = NA_real_))
  }
  if (is.function(eb$method)) {
    iv <- eb$method(vals)
    return(c(estimate = est, ymin = iv[1], ymax = iv[2]))
  }
  iv <- switch(
    eb$method,
    sd = {
      h <- stats::sd(vals) * eb$level
      c(est - h, est + h)
    },
    se = {
      h <- stats::sd(vals) / sqrt(length(vals)) * eb$level
      c(est - h, est + h)
    },
    pi = rb_percentile_interval(vals, eb$level),
    ci = {
      boots <- rb_bootstrap(vals, estimator, n_boot, seed, weights)
      rb_percentile_interval(boots, eb$level)
    },
    stop(sprintf("Unknown errorbar method '%s'", eb$method))
  )
  c(estimate = est, ymin = iv[1], ymax = iv[2])
}

# Interaction labels can collide when category names contain periods. Combine
# integer codes instead, keeping NA as a level for manual ggplot facets only.
rb_group_key <- function(df, include_na = character()) {
  codes <- lapply(names(df), function(name) {
    x <- df[[name]]
    if (name %in% include_na) {
      x <- addNA(x, ifany = TRUE)
    }
    as.integer(as.factor(x))
  })
  interaction(codes, drop = TRUE, lex.order = TRUE)
}

# Aggregate a data frame: for each unique combination of `group_cols`, compute
# the estimate + error interval over `value_col` (the dependent axis), plus the
# grouping/position columns. Returns a tidy frame with columns
# <pos_col>, estimate, ymin, ymax, and the group columns.
rb_aggregate <- function(
  df,
  pos_col,
  value_col,
  group_cols = character(0),
  estimator = "mean",
  errorbar = list("ci", 95),
  n_boot = 1000,
  seed = NULL,
  weights = NULL,
  facet_vars = character()
) {
  keys <- c(group_cols, pos_col)
  if (!is.null(weights)) {
    # Omit groups with no complete pairs. A remaining all-zero group is an
    # error, distinct from a group with no observations.
    keep <- !is.na(weights) & !is.na(df[[value_col]])
    weights <- weights[keep]
    df <- df[keep, , drop = FALSE]
  }
  key_str <- rb_group_key(df[keys], include_na = facet_vars)
  parts <- split(seq_len(nrow(df)), key_str)
  if (!length(parts)) {
    out <- df[0, keys, drop = FALSE]
    out$estimate <- out$ymin <- out$ymax <- numeric()
    return(out)
  }
  rows <- lapply(parts, function(idx) {
    sub <- df[idx, , drop = FALSE]
    agg <- rb_estimate_aggregator(
      sub[[value_col]],
      estimator,
      errorbar,
      n_boot,
      seed,
      weights[idx]
    )
    out <- sub[1, keys, drop = FALSE]
    out$estimate <- agg[["estimate"]]
    out$ymin <- agg[["ymin"]]
    out$ymax <- agg[["ymax"]]
    out
  })
  res <- do.call(rbind, rows)
  rownames(res) <- NULL
  res
}
