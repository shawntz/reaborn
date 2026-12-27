# The reaborn_plot class. A reaborn plot IS a ggplot (it carries the ggplot
# classes), so it composes with the entire ggplot2 grammar: `p + geom_*()`,
# `p + facet_wrap()`, `p + scale_*()`, `p + theme()`. The thin subclass exists
# only to (a) keep a friendly print banner and (b) record the originating
# seaborn-style call for debugging. The seaborn *look* comes from the global
# theme installed by set_theme() (called on package load), exactly mirroring
# how seaborn mutates matplotlib's global rcParams.

#' Wrap a ggplot as a reaborn plot
#'
#' @param plot A ggplot object.
#' @param call Optional originating call, recorded as an attribute.
#' @return The plot with class `reaborn_plot` prepended.
#' @keywords internal
reaborn_plot <- function(plot, call = NULL) {
  if (!inherits(plot, "ggplot")) {
    stop("reaborn_plot() expects a ggplot object")
  }
  if (!inherits(plot, "reaborn_plot")) {
    class(plot) <- c("reaborn_plot", class(plot))
  }
  attr(plot, "reaborn_call") <- call
  plot
}

# Return the source column for a direct lookup. A computed facet has no such
# column: its *result* defines the groups, even if it references many columns.
rb_facet_quo_var <- function(q) {
  expr <- rlang::quo_get_expr(q)
  if (is.symbol(expr)) {
    return(as.character(expr))
  }
  if (
    rlang::is_call(expr, c("$", "[["), n = 2L) &&
      identical(expr[[2]], as.name(".data"))
  ) {
    idx <- expr[[3]]
    if (rlang::is_call(expr, "$")) {
      return(as.character(idx))
    }
    idx <- tryCatch(eval(idx, rlang::quo_get_env(q)), error = function(e) NULL)
    if (rlang::is_string(idx)) {
      return(idx)
    }
  }
  NA_character_
}

# In wrap / grid order, one entry per facet, including computed placeholders.
rb_facet_vars <- function(facet) {
  quos <- c(facet$params$facets, facet$params$rows, facet$params$cols)
  vapply(quos, rb_facet_quo_var, character(1), USE.NAMES = FALSE)
}

rb_facet_value <- function(q, data) {
  label <- rlang::as_label(q)
  value <- tryCatch(rlang::eval_tidy(q, data), error = function(e) {
    stop(
      sprintf("Cannot evaluate facet `%s`: %s", label, conditionMessage(e)),
      call. = FALSE
    )
  })
  if (
    !is.atomic(value) || !is.null(dim(value)) || length(value) != nrow(data)
  ) {
    stop(
      sprintf("Facet `%s` must return one value per observation.", label),
      call. = FALSE
    )
  }
  value
}

# Evaluate before any filtering or aggregation. Give computed values private
# column names, retaining the original quosure names for layout and labellers.
# Facets are ggproto objects (environments), so never edit the caller's facet.
rb_prepare_facets <- function(facet, vars, data, reserved, aggregate) {
  params <- facet$params
  margins <- aggregate && !isFALSE(params$margins %||% FALSE)
  computed <- margins | is.na(vars) | vars %in% intersect(reserved, names(data))
  if (!any(computed)) {
    return(list(data = data, vars = vars, facet = facet))
  }
  if (!is.data.frame(data)) {
    stop("Computed facets require the original `data` frame.", call. = FALSE)
  }

  keys <- paste0(".rb_facet_", seq_along(vars))
  keys <- make.unique(c(names(data), keys))[ncol(data) + seq_along(keys)]
  vars[computed] <- keys[computed]
  original <- data
  i <- 0L
  for (field in c("facets", "rows", "cols")) {
    for (j in seq_along(params[[field]])) {
      i <- i + 1L
      if (computed[i]) {
        q <- params[[field]][[j]]
        data[[vars[i]]] <- rb_facet_value(q, original)
        params$rb_expressions[[vars[i]]] <- q
        params[[field]][[j]] <- rlang::quo_set_expr(q, rlang::sym(vars[i]))
      }
    }
  }
  prepared <- ggplot2::ggproto(
    NULL,
    facet,
    params = params,
    setup_data = rb_facet_layers
  )
  if (margins) {
    return(rb_grid_margins(prepared, vars, data))
  }
  list(data = data, vars = vars, facet = prepared)
}

# Grid margins put an observation in several panels. Ask ggplot2 for those
# memberships before aggregating, including nested and selected margins.
# Keep the original columns for x, y, hue and weights even when a facet uses
# the very same column.
rb_grid_margins <- function(facet, vars, data) {
  keys <- data[vars]
  keys$.row <- seq_len(nrow(keys))
  params <- facet$setup_params(list(keys), facet$params)
  layout <- facet$compute_layout(list(keys), params)
  mapped <- facet$map_data(keys, layout, params)
  labels <- c(names(params$rows), names(params$cols))
  expanded <- data[mapped$.row, , drop = FALSE]
  expanded[vars] <- layout[
    match(mapped$PANEL, layout$PANEL),
    labels,
    drop = FALSE
  ]

  # Base the final layout on the original keys plus independent layers, which
  # can introduce new levels. Only those layers still need margin copies.
  facet$params$rb_keys <- unique(keys[vars])
  facet$compute_layout <- function(data, params) {
    extra <- Filter(function(d) isTRUE(attr(d, "rb_independent")), data)
    ggplot2::FacetGrid$compute_layout(c(list(params$rb_keys), extra), params)
  }
  facet$map_data <- function(data, layout, params) {
    if (!isTRUE(attr(data, "rb_independent"))) {
      params$margins <- FALSE
    }
    ggplot2::FacetGrid$map_data(data, layout, params)
  }
  list(data = expanded, vars = vars, facet = facet, index = mapped$.row)
}

# Independent layers may supply their own unaggregated rows. Evaluate the same
# facet on those rows when available. An annotation with no corresponding
# variables belongs in every panel, as for an ordinary ggplot facet.
rb_facet_layers <- function(data, params) {
  lapply(data, function(layer) {
    missing <- setdiff(names(params$rb_expressions), names(layer))
    if (length(missing) && !is.null(params$rb_keys)) {
      attr(layer, "rb_independent") <- TRUE
    }
    for (key in missing) {
      q <- params$rb_expressions[[key]]
      value <- tryCatch(rlang::eval_tidy(q, layer), error = function(e) NULL)
      if (!is.null(value) && length(value) == nrow(layer)) {
        layer[[key]] <- value
      }
    }
    layer
  })
}

# Re-run a plotter with the panel keys it uses for figure-level grouping.
# For grid margins, expand observation vectors with the same row index as data.
rb_panel_plot <- function(
  p,
  plotter,
  args,
  call,
  aggregate,
  reserved,
  roles = c("x", "y", "hue", "weights")
) {
  p <- reaborn_plot(p, call = call)
  reserved <- c(names(p$data), reserved)
  attr(p, "rb_refacet") <- function(facet, vars) {
    # Removing all panel keys restores the original draw, including its CI.
    if (!length(vars)) {
      return(list(plot = p, facet = facet))
    }
    prepared <- rb_prepare_facets(facet, vars, args$data, reserved, aggregate)
    if (!all(prepared$vars %in% names(prepared$data))) {
      stop("Cannot evaluate facet on the original observations.", call. = FALSE)
    }
    if (!is.null(prepared$index)) {
      for (role in roles) {
        v <- args[[role]]
        if (length(v) > 1L || (role == "weights" && is.numeric(v))) {
          args[[role]] <- v[prepared$index]
        }
      }
    }
    args$data <- prepared$data
    args$.facet_vars <- unique(c(args$.facet_vars, prepared$vars))
    plot <- do.call(plotter, args)
    if (!is.null(args$weights) && !nrow(plot$data)) {
      plot <- plot +
        ggplot2::geom_blank(
          data = unique(args$data[args$.facet_vars]),
          inherit.aes = FALSE
        )
    }
    list(plot = plot, facet = prepared$facet)
  }
  p
}

# Model fits and distributions have their own data frames for predictions,
# bands and overlays. Run the original calculation once per observed panel,
# then keep the original scales, mappings and guides across all panels.
rb_stat_plot <- function(p, plotter, args, call) {
  rebuild <- function(data, .facet_vars, ...) {
    inputs <- list(...)
    roles <- intersect(c("x", "y", "hue", "weights"), names(inputs))
    groups <- rb_group_key(data[.facet_vars], include_na = .facet_vars)
    # A panel with no complete rows has no fit. Drop it before calling a
    # model or density estimator that requires a nonempty sample.
    v <- do.call(rb_assign_variables, c(list(data = data), inputs[roles]))
    keep <- stats::complete.cases(v$data)
    rows <- split(which(keep), groups[keep], drop = TRUE)
    if (!length(rows)) {
      stop("No complete observations for the requested panels.", call. = FALSE)
    }
    panels <- lapply(rows, function(i) {
      sub <- inputs
      for (role in roles) {
        v <- inputs[[role]]
        if (length(v) > 1L) {
          value <- v[i]
          sub[[role]] <- if (is.character(value) && length(value) == 1L) {
            I(value)
          } else {
            value
          }
        }
      }
      sub$data <- data[i, , drop = FALSE]
      do.call(plotter, sub)
    })

    combine <- function(fetch) {
      pieces <- lapply(seq_along(panels), function(i) {
        frame <- fetch(panels[[i]])
        if (is.null(frame)) {
          return(NULL)
        }
        keys <- data[rows[[i]][1L], .facet_vars, drop = FALSE]
        frame[.facet_vars] <- keys[rep(1L, nrow(frame)), , drop = FALSE]
        frame
      })
      do.call(rbind, pieces)
    }

    out <- reaborn_plot(p, call)
    out$data <- combine(function(panel) panel$data)
    out$layers <- lapply(seq_along(p$layers), function(j) {
      layer <- p$layers[[j]]
      if (!is.data.frame(layer$data)) {
        return(layer)
      }
      values <- combine(function(panel) {
        # A histogram may lack a KDE overlay in a sparse panel.
        if (length(panel$layers) >= j) panel$layers[[j]]$data
      })
      # Layers are ggproto objects shared with the original plot.
      ggplot2::ggproto(
        NULL,
        layer,
        data = values %||% layer$data[0, , drop = FALSE]
      )
    })
    out
  }
  # A facet name may collide with a field unique to a secondary layer.
  rb_panel_plot(p, rebuild, args, call, TRUE, reserved = names(args$data))
}

#' Add to a reaborn plot, preserving its class
#'
#' Ensures `reaborn_plot + <ggplot component>` stays a `reaborn_plot` so the
#' composed object keeps printing through reaborn and remains chainable.
#'
#' Categorical plots collapse their data (via `rb_cat_setup()`, and for
#' bar/point/count an estimator aggregation), so the facet variable is absent
#' from the plotted data. When such a plot carries a re-aggregation hook and the
#' user adds a facet, we rebuild it with the facet columns forwarded through
#' setup + aggregation (the same `.facet_vars` path `catplot()` uses) and then
#' apply the user's facet -- so each panel shows, and for aggregating kinds
#' re-estimates, its own subset instead of one shared full-data summary (#73).
#' @param e1 A reaborn plot.
#' @param e2 A ggplot component (geom, scale, theme, facet, ...).
#' @return A reaborn plot.
#' @keywords internal
#' @export
"+.reaborn_plot" <- function(e1, e2) {
  refacet <- attr(e1, "rb_refacet")
  # ggplot2 adds list elements internally, bypassing this method. Replay
  # plain lists here so nested facets also rebuild from the original rows.
  # Classed objects such as labels and themes must remain single components.
  if (!is.null(refacet) && is.list(e2) && !is.object(e2)) {
    for (component in e2) {
      e1 <- e1 + component
    }
    return(e1)
  }
  if (!is.null(refacet) && inherits(e2, "Facet")) {
    result <- refacet(e2, rb_facet_vars(e2))
    rebuilt <- result$plot
    # Replay additions once, skipping all superseded facets. Disable the
    # hook during replay so adding the prepared facet cannot recurse.
    attr(rebuilt, "rb_refacet") <- NULL
    pending <- attr(e1, "rb_pending")
    for (comp in pending) {
      rebuilt <- rebuilt + comp
    }
    res <- rebuilt + result$facet
    # A later replacement needs the original rows, not the previous groups.
    attr(res, "rb_refacet") <- refacet
    attr(res, "rb_pending") <- pending
    attr(res, "reaborn_call") <- attr(e1, "reaborn_call")
    return(res)
  }
  res <- NextMethod()
  if (inherits(res, "ggplot") && !inherits(res, "reaborn_plot")) {
    class(res) <- c("reaborn_plot", class(res))
    attr(res, "reaborn_call") <- attr(e1, "reaborn_call")
  }
  # Carry the hook (and any components added before faceting) forward so
  # `barplot(...) + scale_*() + facet_wrap(...)` still re-aggregates per panel.
  if (!is.null(refacet)) {
    attr(res, "rb_refacet") <- refacet
    attr(res, "rb_pending") <- c(attr(e1, "rb_pending") %||% list(), list(e2))
  }
  res
}

#' @export
print.reaborn_plot <- function(x, ...) {
  # Render through ggplot2's printer; the active global theme (set by
  # set_theme()) supplies the seaborn look, while any theme elements the user
  # added to the plot take precedence over it.
  NextMethod()
  invisible(x)
}
