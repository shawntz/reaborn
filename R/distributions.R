# Distribution plots: histplot, kdeplot, ecdfplot, rugplot, displot. Ports of
# seaborn/distributions.py. The statistics (bin counts, KDE density, ECDF) are
# computed in R via the exact scipy/numpy ports in core-density.R, then drawn
# with geoms, so reaborn does not inherit ggplot2's different binning/bandwidth.

# Resolve observation weights before complete-case filtering. Unlike scalar
# aesthetics, a weight vector must already align with the input rows.
rb_dist_base <- function(data, v, weights) {
  v$data$weights <- rb_weight_vector(data, weights, nrow(v$data))
  rb_make_base(data, v, names(v$data))
}

rb_dist_mass <- function(total) {
  if (!is.finite(total) || total <= 0) {
    stop("Distribution weights must have positive finite mass.", call. = FALSE)
  }
  total
}

# Weighted bin counts for one group on fixed edges. Underflow and overflow
# indices fall outside the factor levels, so tapply drops those rows. Only
# the last bin includes its right endpoint, in both one and two dimensions.
.rb_bin_counts <- function(x, edges, weights = NULL) {
  w <- weights %||% rep(1, length(x))
  idx <- findInterval(x, edges, rightmost.closed = TRUE)
  counts <- numeric(length(edges) - 1)
  tab <- tapply(w, factor(idx, levels = seq_along(counts)), sum)
  counts[!is.na(tab)] <- tab[!is.na(tab)]
  counts
}

# Weighted 2-D bin counts on fixed x/y edges, returned as an
# (nx-1) x (ny-1) matrix indexed [x bin, y bin] (the numpy.histogram2d layout).
.rb_bin_counts_2d <- function(x, y, x_edges, y_edges, weights = NULL) {
  w <- weights %||% rep(1, length(x))
  nx <- length(x_edges) - 1
  ny <- length(y_edges) - 1
  ix <- findInterval(x, x_edges, rightmost.closed = TRUE)
  iy <- findInterval(y, y_edges, rightmost.closed = TRUE)
  fx <- factor(ix, levels = seq_len(nx))
  fy <- factor(iy, levels = seq_len(ny))
  tab <- tapply(w, list(fx, fy), sum)
  counts <- matrix(0, nx, ny)
  counts[!is.na(tab)] <- tab[!is.na(tab)]
  counts
}

# Normalize counts on either a 1-D or 2-D grid. Compute the total on the
# original bin masses, before accumulating along each axis.
.rb_hist_stat <- function(
  counts,
  widths,
  stat,
  total = NULL,
  cumulative = FALSE
) {
  tot <- total %||% sum(counts)
  if (cumulative) {
    # Integrating a density cancels the bin width (or cell area).
    stat <- switch(stat, density = "probability", frequency = "count", stat)
    if (is.matrix(counts)) {
      # Assign in place so even a single row or column retains its dimension.
      for (j in seq_len(ncol(counts))) {
        counts[, j] <- cumsum(counts[, j])
      }
      for (i in seq_len(nrow(counts))) {
        counts[i, ] <- cumsum(counts[i, ])
      }
    } else {
      counts <- cumsum(counts)
    }
  }
  if (stat %in% c("density", "probability", "proportion", "percent")) {
    rb_dist_mass(tot)
  }
  switch(
    stat,
    count = counts,
    frequency = counts / widths,
    density = counts / (tot * widths),
    probability = ,
    proportion = counts / tot,
    percent = counts / tot * 100,
    stop(sprintf("Unknown stat '%s'", stat))
  )
}

#' Plot a univariate or bivariate histogram
#'
#' Port of `seaborn.histplot`. Returns a [reaborn_plot].
#'
#' When both `x` and `y` are supplied, `histplot()` draws a single 2-D count
#' heatmap (like `seaborn.histplot(x, y)`). In that bivariate case `hue` is
#' ignored, with a warning, and the hue-based color controls (`palette`,
#' `hue_order`, `hue_norm`) do not apply; the fill is driven by `cmap`, which
#' defaults to a light sequential ramp built from `color`.
#'
#' @param data A data frame.
#' @param x,y Column name/vector for the histogram variable (use `y` for a
#'   horizontal histogram).
#' @param hue Grouping variable for color.
#' @param weights Optional observation weights.
#' @param stat One of `"count"`, `"frequency"`, `"density"`, `"probability"`,
#'   `"proportion"`, `"percent"`.
#' @param bins,binwidth,binrange,discrete Binning controls (see [rb_hist_bins]).
#' @param cumulative Accumulate counts.
#' @param common_bins,common_norm Share bins/normalization across hue groups.
#' @param multiple `"layer"`, `"stack"`, `"fill"`, or `"dodge"`.
#' @param element `"bars"` or `"step"`.
#' @param fill Whether to fill the bars.
#' @param shrink Shrink bar widths by this factor.
#' @param kde Overlay a KDE curve. When adding a manual ggplot2 facet,
#'   each panel uses its own observations for the bars and curve. Bin edges
#'   remain shared across panels.
#' @param kde_kws Arguments for the KDE (e.g. `bw_adjust`).
#' @param thresh Bivariate-only. Cells with a value at or below `thresh` are left
#'   transparent (default `0`, so empty cells are blank); `NULL` fills every cell.
#' @param cbar,cbar_kws Bivariate-only. Draw a color bar for the counts;
#'   `cbar_kws` accepts `width` (the bar width in points).
#' @param palette,hue_order,hue_norm,color Color controls.
#' @param cmap Bivariate-only colormap (name, `reaborn_cmap`, or color vector);
#'   defaults to a light sequential ramp built from `color`.
#' @param legend Show the legend.
#' @param ... Passed to the bar geom.
#' @return A `reaborn_plot`.
#' @param .facet_vars Internal; facet columns forwarded by the figure-level dispatchers (catplot/displot/relplot). Not intended for direct use.
#' @examples
#' penguins <- load_dataset("penguins")
#' histplot(data = penguins, x = "flipper_length_mm", hue = "species")
#'
#' # Stack the hue groups
#' histplot(data = penguins, x = "flipper_length_mm", hue = "species", multiple = "stack")
#' @export
histplot <- function(
  data = NULL,
  x = NULL,
  y = NULL,
  hue = NULL,
  weights = NULL,
  stat = "count",
  bins = "auto",
  binwidth = NULL,
  binrange = NULL,
  discrete = NULL,
  cumulative = FALSE,
  common_bins = TRUE,
  common_norm = TRUE,
  multiple = "layer",
  element = "bars",
  fill = TRUE,
  shrink = 1,
  kde = FALSE,
  kde_kws = NULL,
  thresh = 0,
  cbar = FALSE,
  cbar_kws = NULL,
  palette = NULL,
  hue_order = NULL,
  hue_norm = NULL,
  color = NULL,
  cmap = NULL,
  legend = TRUE,
  .facet_vars = NULL,
  ...
) {
  .args <- c(as.list(environment()), list(...))
  .self <- sys.function()
  # Bivariate: a 2-D count heatmap when both x and y are supplied, mirroring
  # seaborn's `histplot(x, y)`. Bins both variables and maps cell fill to the
  # binned statistic through a continuous colormap.
  if (!is.null(x) && !is.null(y)) {
    if (!is.null(hue)) {
      rb_warn_bivariate_hue("histograms")
    }
    p <- rb_histplot_bivariate(
      data = data,
      x = x,
      y = y,
      weights = weights,
      stat = stat,
      bins = bins,
      binwidth = binwidth,
      binrange = binrange,
      discrete = discrete,
      cumulative = cumulative,
      thresh = thresh,
      cbar = cbar,
      cbar_kws = cbar_kws,
      color = color,
      cmap = cmap,
      legend = legend,
      .facet_vars = .facet_vars,
      ...
    )
    return(rb_panel_plot(
      p,
      .self,
      .args,
      match.call(),
      TRUE,
      reserved = c(".x", ".y", ".w")
    ))
  }

  horizontal <- is.null(x) && !is.null(y)
  vvar <- if (horizontal) y else x
  v <- rb_assign_variables(data, val = vvar, hue = hue)
  mb <- rb_dist_base(data, v, weights)
  vd <- mb$vd
  vals <- vd[["val"]]
  facet_vars <- intersect(.facet_vars %||% character(0), names(mb$base))
  wts <- vd[["weights"]]

  hue_present <- "hue" %in% names(vd)
  if (hue_present) {
    levels <- rb_categorical_order(vd[["hue"]], hue_order)
    groups <- factor(as.character(vd[["hue"]]), levels = levels)
    colors <- rb_categorical_colors(length(levels), palette)
  } else {
    levels <- "_all"
    groups <- factor(rep("_all", length(vals)))
    colors <- color %||% color_palette(.reaborn_get("palette", "deep"), 1)
  }
  names(colors) <- levels

  # Bin edges: shared across groups when common_bins (the default).
  if (isTRUE(discrete)) {
    discrete <- TRUE
  } else {
    discrete <- isTRUE(discrete)
  }
  edges <- rb_hist_bins(vals, bins, binrange, binwidth, discrete)
  widths <- diff(edges) * shrink
  mids <- edges[-length(edges)] + diff(edges) / 2
  in_range <- vals >= edges[1L] & vals <= edges[length(edges)]
  grand_total <- if (is.null(wts)) sum(in_range) else sum(wts[in_range])

  # Per-group statistic, split by hue level and (for displot) facet combination.
  work <- data.frame(.val = vals, .group = groups, stringsAsFactors = FALSE)
  for (fv in facet_vars) {
    work[[fv]] <- mb$base[[fv]]
  }
  if (!is.null(wts)) {
    work$.w <- wts
  }
  combos <- unique(work[c(".group", facet_vars)])
  bars <- do.call(
    rbind,
    lapply(seq_len(nrow(combos)), function(i) {
      sel <- work$.group == combos$.group[i]
      for (fv in facet_vars) {
        sel <- sel & as.character(work[[fv]]) == as.character(combos[i, fv])
      }
      gx <- work$.val[sel]
      gw <- if (!is.null(wts)) work$.w[sel] else NULL
      cnt <- .rb_bin_counts(gx, edges, gw)
      total <- if (common_norm) grand_total else NULL
      yval <- .rb_hist_stat(cnt, diff(edges), stat, total, cumulative)
      row <- data.frame(
        group = combos$.group[i],
        xmid = mids,
        xmin = mids - widths / 2,
        xmax = mids + widths / 2,
        y = yval,
        stringsAsFactors = FALSE
      )
      for (fv in facet_vars) {
        row[[fv]] <- combos[i, fv]
      }
      row
    })
  )
  bars$group <- factor(bars$group, levels = levels)

  # Positioning for `multiple`.
  bars <- rb_hist_position(bars, multiple, facet_vars)

  # Build the plot. For horizontal, swap x/y roles.
  alpha <- rb_hist_alpha(fill, hue_present, multiple, element, kde)
  edge_col <- "white"
  p <- ggplot2::ggplot(bars)
  rect_aes <- if (horizontal) {
    ggplot2::aes(
      ymin = .data$xmin,
      ymax = .data$xmax,
      xmin = .data$ymin,
      xmax = .data$ymax,
      fill = .data$group
    )
  } else {
    ggplot2::aes(
      xmin = .data$xmin,
      xmax = .data$xmax,
      ymin = .data$ymin,
      ymax = .data$ymax,
      fill = .data$group
    )
  }
  if (element == "bars") {
    p <- p +
      ggplot2::geom_rect(
        rect_aes,
        colour = edge_col,
        linewidth = .rb_lw(0.5),
        alpha = alpha,
        show.legend = hue_present,
        ...
      )
  } else {
    # step: outline only
    step_aes <- if (horizontal) {
      ggplot2::aes(x = .data$y, y = .data$xmid, colour = .data$group)
    } else {
      ggplot2::aes(x = .data$xmid, y = .data$y, colour = .data$group)
    }
    p <- p +
      ggplot2::geom_step(
        step_aes,
        direction = "mid",
        show.legend = hue_present,
        ...
      )
  }

  p <- p + ggplot2::scale_fill_manual(values = colors, name = v$names$hue)
  # The colour scale is only needed when something is stroked by group (step
  # element or KDE overlay); adding it otherwise warns about unused levels.
  if (element == "step" || isTRUE(kde)) {
    p <- p + ggplot2::scale_colour_manual(values = colors, name = v$names$hue)
  }
  if (!hue_present) {
    p <- p + ggplot2::guides(fill = "none", colour = "none")
  }

  # KDE overlay (scaled to the histogram when stat allows).
  if (isTRUE(kde)) {
    p <- rb_add_kde_overlay(
      p,
      vals,
      groups,
      levels,
      colors,
      stat,
      horizontal,
      kde_kws,
      edges,
      grand_total,
      common_norm
    )
  }

  # matplotlib-style breaks; the count axis starts exactly at 0 (bars on axis).
  count_expand <- ggplot2::expansion(mult = c(0, 0.05))
  if (horizontal) {
    p <- p +
      ggplot2::scale_x_continuous(
        breaks = rb_mpl_breaks(),
        expand = count_expand
      ) +
      ggplot2::scale_y_continuous(breaks = rb_mpl_breaks())
  } else {
    p <- p +
      ggplot2::scale_x_continuous(breaks = rb_mpl_breaks()) +
      ggplot2::scale_y_continuous(
        breaks = rb_mpl_breaks(),
        expand = count_expand
      )
  }

  ylab <- rb_stat_label(stat)
  # seaborn places the hue legend inside the axes (best corner).
  ld <- if (horizontal) {
    list(x = bars$y, y = bars$xmid)
  } else {
    list(x = bars$xmid, y = bars$ymax)
  }
  p <- rb_finish_plot(
    p,
    xlab = if (horizontal) ylab else v$names$val,
    ylab = if (horizontal) v$names$val else ylab,
    legend = if (isFALSE(legend)) FALSE else "auto",
    legend_data = ld,
    any_legend = hue_present,
    breaks = FALSE
  )
  # Reuse the original bin grid so panel counts compare like with like.
  .args$bins <- edges
  .args$binwidth <- NULL
  .args$discrete <- FALSE
  rb_stat_plot(p, .self, .args, match.call())
}

# Apply stacking / filling / dodging to the per-group bar frame.
rb_hist_position <- function(bars, multiple, facet_vars = character()) {
  bars$ymin <- 0
  bars$ymax <- bars$y
  if (multiple %in% c("stack", "fill")) {
    # A repeated bin midpoint in a different facet starts a new stack.
    key <- rb_group_key(bars[c(facet_vars, "xmid")], include_na = facet_vars)
    for (idx in split(seq_len(nrow(bars)), key)) {
      idx <- idx[order(bars$group[idx])]
      cum <- cumsum(bars$y[idx])
      total <- cum[length(cum)]
      if (multiple == "fill" && total > 0) {
        cum <- cum / total
      }
      bars$ymin[idx] <- c(0, cum[-length(cum)])
      bars$ymax[idx] <- cum
    }
  } else if (multiple == "dodge") {
    split_by <- split(seq_len(nrow(bars)), bars$xmid)
    for (idx in split_by) {
      g <- bars$group[idx]
      n <- length(levels(g))
      pos <- as.integer(g)
      w <- (bars$xmax[idx] - bars$xmin[idx])
      x0 <- bars$xmin[idx]
      bars$xmin[idx] <- x0 + (pos - 1) * w / n
      bars$xmax[idx] <- x0 + pos * w / n
    }
  }
  bars
}

# seaborn's default histogram alpha (distributions.py).
rb_hist_alpha <- function(fill, hue, multiple, element, kde) {
  if (!fill) {
    return(1)
  }
  if (hue && multiple == "layer") {
    return(if (element == "bars") 0.5 else 0.25)
  }
  if (kde) {
    return(0.5)
  }
  0.75
}

# Axis label for a histogram statistic.
rb_stat_label <- function(stat) {
  switch(
    stat,
    count = "Count",
    frequency = "Frequency",
    density = "Density",
    probability = "Probability",
    proportion = "Proportion",
    percent = "Percent",
    stat
  )
}

# Overlay KDE curves on a histogram, rescaled to match the histogram's stat.
rb_add_kde_overlay <- function(
  p,
  vals,
  groups,
  levels,
  colors,
  stat,
  horizontal,
  kde_kws,
  edges,
  grand_total,
  common_norm
) {
  kk <- kde_kws %||% list()
  curves <- do.call(
    rbind,
    lapply(levels, function(lv) {
      gx <- vals[groups == lv]
      if (sum(!is.na(gx)) < 2) {
        return(NULL)
      }
      est <- rb_gaussian_kde(gx, bw_adjust = kk$bw_adjust %||% 1)
      n <- if (common_norm) grand_total else length(gx)
      binw <- mean(diff(edges))
      scale <- switch(
        stat,
        count = length(gx) * binw,
        frequency = length(gx),
        probability = ,
        proportion = length(gx) / n,
        percent = length(gx) / n * 100,
        density = 1
      )
      data.frame(
        group = lv,
        x = est$x,
        y = est$y * scale,
        stringsAsFactors = FALSE
      )
    })
  )
  if (is.null(curves)) {
    return(p)
  }
  curves$group <- factor(curves$group, levels = levels)
  line_aes <- if (horizontal) {
    ggplot2::aes(x = .data$y, y = .data$x, colour = .data$group)
  } else {
    ggplot2::aes(x = .data$x, y = .data$y, colour = .data$group)
  }
  p +
    ggplot2::geom_line(
      data = curves,
      mapping = line_aes,
      linewidth = rb_line_default_width(),
      show.legend = FALSE
    )
}

# Warn that `hue` is dropped in a bivariate distribution plot: reaborn computes a
# single 2-D histogram / density and does not yet layer bivariate distributions
# by hue the way seaborn does (stacking one mesh / contour set per level).
rb_warn_bivariate_hue <- function(what) {
  warning(
    sprintf(
      "`hue` is ignored for bivariate %s; reaborn does not yet layer them by hue.",
      what
    ),
    call. = FALSE
  )
}

# Bivariate histogram: a 2-D count heatmap. Ports seaborn's
# `_DistributionPlotter.plot_bivariate_histogram` for the single-group case
# (mirroring the bivariate KDE, hue is not split). Bins x and y independently,
# turns the 2-D counts into the requested `stat`, and colours each cell through a
# continuous colormap.
rb_histplot_bivariate <- function(
  data,
  x,
  y,
  weights,
  stat,
  bins,
  binwidth,
  binrange,
  discrete,
  cumulative,
  thresh,
  cbar,
  cbar_kws,
  color,
  cmap,
  legend,
  .facet_vars,
  ...
) {
  v <- rb_assign_variables(data, x = x, y = y)
  mb <- rb_dist_base(data, v, weights)
  vd <- mb$vd
  xv <- vd[["x"]]
  yv <- vd[["y"]]
  wts <- vd[["weights"]]
  facet_vars <- intersect(.facet_vars %||% character(0), names(mb$base))

  # Bin edges are computed once over all data (common_bins) so cells align
  # across facets; seaborn bins x and y independently.
  disc <- isTRUE(discrete)
  x_edges <- rb_hist_bins(xv, bins, binrange, binwidth, disc)
  y_edges <- rb_hist_bins(yv, bins, binrange, binwidth, disc)
  area <- outer(diff(x_edges), diff(y_edges))
  x_mids <- x_edges[-length(x_edges)] + diff(x_edges) / 2
  y_mids <- y_edges[-length(y_edges)] + diff(y_edges) / 2

  # Per-(facet) cell statistic.
  work <- data.frame(.x = xv, .y = yv, stringsAsFactors = FALSE)
  for (fv in facet_vars) {
    work[[fv]] <- mb$base[[fv]]
  }
  if (!is.null(wts)) {
    work$.w <- wts
  }
  combos <- if (length(facet_vars)) {
    unique(work[facet_vars])
  } else {
    data.frame(.all = 1)
  }
  cells <- do.call(
    rbind,
    lapply(seq_len(nrow(combos)), function(i) {
      sel <- rep(TRUE, nrow(work))
      for (fv in facet_vars) {
        sel <- sel & work[[fv]] %in% combos[[fv]][i]
      }
      gw <- if (!is.null(wts)) work$.w[sel] else NULL
      counts <- .rb_bin_counts_2d(
        work$.x[sel],
        work$.y[sel],
        x_edges,
        y_edges,
        gw
      )
      z <- rb_hist_stat_2d(counts, area, stat, cumulative)
      row <- data.frame(
        xmid = rep(x_mids, times = length(y_mids)),
        xmin = rep(x_edges[-length(x_edges)], times = length(y_mids)),
        xmax = rep(x_edges[-1], times = length(y_mids)),
        ymin = rep(y_edges[-length(y_edges)], each = length(x_mids)),
        ymax = rep(y_edges[-1], each = length(x_mids)),
        z = as.vector(z),
        stringsAsFactors = FALSE
      )
      for (fv in facet_vars) {
        row[[fv]] <- combos[i, fv]
      }
      row
    })
  )

  # Colour norm runs from 0 to the largest cell value.
  vmax <- max(cells$z, 0)
  # Cells at or below the threshold are left transparent (seaborn's default
  # thresh = 0 blanks empty cells); thresh = NULL fills every cell.
  if (!is.null(thresh)) {
    cells$z[cells$z <= thresh] <- NA
  }

  # Default colormap is a light sequential ramp from the seed colour (the
  # convention reaborn already uses for filled bivariate KDE); a supplied `cmap`
  # (name, reaborn_cmap, or colour vector) overrides it.
  col <- color %||% color_palette(.reaborn_get("palette", "deep"), 1)
  cmap_obj <- if (is.null(cmap)) {
    light_palette(col, as_cmap = TRUE)
  } else if (inherits(cmap, "reaborn_cmap")) {
    cmap
  } else if (is.character(cmap) && length(cmap) == 1) {
    color_palette(cmap, as_cmap = TRUE)
  } else {
    blend_palette(cmap, as_cmap = TRUE)
  }
  cmap_cols <- attr(cmap_obj, "colors")

  # The colour bar is a legend; `legend = FALSE` suppresses it as it does the
  # hue legend elsewhere, so gate every colorbar branch on both flags.
  show_cbar <- isTRUE(cbar) && !isFALSE(legend)

  p <- ggplot2::ggplot(cells) +
    ggplot2::geom_rect(
      ggplot2::aes(
        xmin = .data$xmin,
        xmax = .data$xmax,
        ymin = .data$ymin,
        ymax = .data$ymax,
        fill = .data$z
      ),
      ...
    ) +
    ggplot2::scale_fill_gradientn(
      colours = cmap_cols,
      limits = c(0, vmax),
      oob = scales::squish,
      na.value = "transparent",
      guide = if (show_cbar) "colourbar" else "none",
      name = NULL
    ) +
    ggplot2::scale_x_continuous(breaks = rb_mpl_breaks(), expand = c(0, 0)) +
    ggplot2::scale_y_continuous(breaks = rb_mpl_breaks(), expand = c(0, 0))

  p <- rb_finish_plot(
    p,
    xlab = v$names$x,
    ylab = v$names$y,
    legend = if (show_cbar) "auto" else FALSE,
    any_legend = FALSE,
    breaks = FALSE
  )
  # Style the colour bar like seaborn's default vertical matplotlib colorbar:
  # a thin, frameless, full-height bar with a single outward tick (see heatmap).
  if (show_cbar) {
    ctx <- plotting_context()
    ck <- cbar_kws %||% list()
    p <- p +
      ggplot2::theme(
        legend.key.width = grid::unit(ck$width %||% 15, "pt"),
        legend.key.height = grid::unit(1, "null"),
        legend.frame = ggplot2::element_blank(),
        legend.ticks = ggplot2::element_line(
          colour = .rb_col(DARK_GRAY),
          linewidth = .rb_lw(ctx$ytick.major.width)
        ),
        legend.ticks.length = grid::unit(c(-ctx$ytick.major.size, 0), "pt")
      )
  }
  reaborn_plot(p, call = match.call())
}

# 2-D histogram statistic for a matrix of bin counts, matching seaborn's
# Histogram estimator (density/frequency divide by cell area; the cumulative
# form accumulates counts along both axes).
rb_hist_stat_2d <- function(counts, area, stat, cumulative = FALSE) {
  .rb_hist_stat(counts, area, stat, cumulative = cumulative)
}

#' Plot a univariate or bivariate kernel density estimate
#'
#' Estimate a distribution with Gaussian kernels. Returns a [reaborn_plot].
#'
#' Weighted estimates use the weighted sample covariance and effective sample
#' size to select the bandwidth. With `common_norm = TRUE`, each group's share
#' of the total weight scales its density or cumulative curve. With
#' `common_norm = FALSE`, each group is normalized independently.
#'
#' @inheritParams histplot
#' @param weights A column name or numeric vector with one weight per original
#'   observation. Weights must be finite and nonnegative. Missing observations
#'   and weights are omitted together. Each group needs positive total weight
#'   and positive variance in every direction. Weighted estimates require
#'   `multiple = "layer"`. Weighted bivariate estimates do not support
#'   `cumulative = TRUE`, clipping, or facets.
#' @param fill Fill under the density curve (default `FALSE`).
#' @param multiple `"layer"`, `"stack"`, or `"fill"`.
#' @param common_norm,common_grid Share normalization / evaluation grid across
#'   hue groups.
#' @param cumulative Plot the cumulative distribution.
#' @param bw_method,bw_adjust Bandwidth controls (scipy-compatible).
#' @param gridsize,cut,clip KDE grid controls.
#' @param levels,thresh Bivariate contour levels and density threshold.
#'   Manual ggplot2 facets are supported for univariate curves. Adding facets
#'   to bivariate contours raises an error because the contour breaks depend
#'   on the fitted surface.
#' @return A `reaborn_plot`.
#' @param log_scale Reserved for compatibility.
#' @param .facet_vars Internal; facet columns forwarded by the figure-level dispatchers (catplot/displot/relplot). Not intended for direct use.
#' @examples
#' penguins <- load_dataset("penguins")
#' kdeplot(x = c(0, 2, 6), weights = c(8, 1, 1))
#' kdeplot(data = penguins, x = "flipper_length_mm", hue = "species", fill = TRUE)
#' kdeplot(data = penguins, x = "flipper_length_mm", hue = "species", multiple = "stack")
#' @export
kdeplot <- function(
  data = NULL,
  x = NULL,
  y = NULL,
  hue = NULL,
  weights = NULL,
  palette = NULL,
  hue_order = NULL,
  hue_norm = NULL,
  color = NULL,
  fill = NULL,
  multiple = "layer",
  common_norm = TRUE,
  common_grid = FALSE,
  cumulative = FALSE,
  bw_method = "scott",
  bw_adjust = 1,
  log_scale = NULL,
  levels = 10,
  thresh = 0.05,
  gridsize = 200,
  cut = 3,
  clip = NULL,
  legend = TRUE,
  .facet_vars = NULL,
  ...
) {
  .args <- c(as.list(environment()), list(...))
  .self <- sys.function()
  bivariate <- !is.null(x) && !is.null(y)
  if (!is.null(weights) && !identical(multiple, "layer")) {
    stop("Weighted KDE requires `multiple = \"layer\"`.", call. = FALSE)
  }
  if (bivariate) {
    if (
      !is.null(weights) && (cumulative || !is.null(clip) || length(.facet_vars))
    ) {
      stop(
        "Weighted bivariate KDE does not support cumulative, clip or facets.",
        call. = FALSE
      )
    }
    if (!is.null(hue)) {
      rb_warn_bivariate_hue("densities")
    }
    return(rb_kdeplot_bivariate(
      data,
      x,
      y,
      weights,
      bw_method,
      color,
      fill,
      levels,
      thresh,
      bw_adjust,
      gridsize,
      cut,
      legend,
      ...
    ))
  }

  horizontal <- is.null(x) && !is.null(y)
  vvar <- if (horizontal) y else x
  v <- rb_assign_variables(data, val = vvar, hue = hue)
  mb <- rb_dist_base(data, v, weights)
  vd <- mb$vd
  vals <- vd[["val"]]

  hue_present <- "hue" %in% names(vd)
  if (hue_present) {
    lv <- rb_categorical_order(vd[["hue"]], hue_order)
    groups <- factor(as.character(vd[["hue"]]), levels = lv)
    colors <- stats::setNames(rb_categorical_colors(length(lv), palette), lv)
  } else {
    lv <- "_all"
    groups <- factor(rep("_all", length(vals)))
    colors <- stats::setNames(
      color %||% color_palette(.reaborn_get("palette", "deep"), 1),
      lv
    )
  }

  wts <- vd[["weights"]]
  total <- if (is.null(wts)) length(vals) else rb_dist_mass(sum(wts))
  shared_clip <- clip
  facet_vars <- intersect(.facet_vars %||% character(0), names(mb$base))
  work <- data.frame(.val = vals, .group = groups, stringsAsFactors = FALSE)
  for (fv in facet_vars) {
    work[[fv]] <- mb$base[[fv]]
  }
  combos <- unique(work[c(".group", facet_vars)])

  curves <- do.call(
    rbind,
    lapply(seq_len(nrow(combos)), function(i) {
      sel <- work$.group == combos$.group[i]
      for (fv in facet_vars) {
        sel <- sel & as.character(work[[fv]]) == as.character(combos[i, fv])
      }
      idx <- which(sel)
      gx <- work$.val[idx]
      gw <- wts[idx]
      if (!length(idx) || (is.null(gw) && length(idx) < 2)) {
        return(NULL)
      }
      est <- rb_gaussian_kde(
        gx,
        bw_method,
        bw_adjust,
        gridsize,
        cut,
        shared_clip,
        weights = gw,
        cumulative = cumulative
      )
      if (common_norm) {
        mass <- if (is.null(gw)) length(gx) else sum(gw)
        est$y <- est$y * (mass / total)
      }
      row <- data.frame(
        group = combos$.group[i],
        x = est$x,
        y = est$y,
        stringsAsFactors = FALSE
      )
      for (fv in facet_vars) {
        row[[fv]] <- combos[i, fv]
      }
      row
    })
  )
  curves$group <- factor(curves$group, levels = lv)

  # multiple = stack / fill positioning (on a shared grid).
  if (multiple %in% c("stack", "fill") && hue_present && common_grid) {
    curves <- rb_kde_stack(curves, multiple, lv)
  }

  do_fill <- isTRUE(fill)
  aes_line <- if (horizontal) {
    ggplot2::aes(
      x = .data$y,
      y = .data$x,
      colour = .data$group,
      group = .data$group
    )
  } else {
    ggplot2::aes(
      x = .data$x,
      y = .data$y,
      colour = .data$group,
      group = .data$group
    )
  }
  p <- ggplot2::ggplot(curves)
  if (do_fill) {
    fill_aes <- if (horizontal) {
      ggplot2::aes(
        y = .data$x,
        xmin = 0,
        xmax = .data$y,
        fill = .data$group,
        group = .data$group
      )
    } else {
      ggplot2::aes(
        x = .data$x,
        ymin = 0,
        ymax = .data$y,
        fill = .data$group,
        group = .data$group
      )
    }
    p <- p +
      ggplot2::geom_ribbon(
        fill_aes,
        alpha = 0.25,
        colour = NA,
        show.legend = hue_present
      ) +
      ggplot2::scale_fill_manual(values = colors, name = v$names$hue)
    # Match seaborn's filled-KDE legend handle: a translucent patch outlined in
    # the full hue color (the density curve's line color), not a flat fill chip.
    if (hue_present) {
      p <- p +
        ggplot2::guides(
          fill = ggplot2::guide_legend(
            override.aes = list(
              colour = unname(colors[lv]),
              linewidth = rb_line_default_width()
            )
          )
        )
    }
  }
  p <- p +
    ggplot2::geom_line(
      aes_line,
      orientation = if (horizontal && !is.null(wts)) "y" else NA,
      linewidth = rb_line_default_width(),
      show.legend = hue_present && !do_fill,
      ...
    ) +
    ggplot2::scale_colour_manual(values = colors, name = v$names$hue)
  if (!hue_present) {
    p <- p + ggplot2::guides(colour = "none", fill = "none")
  }

  count_expand <- ggplot2::expansion(mult = c(0, 0.05))
  if (horizontal) {
    p <- p +
      ggplot2::scale_x_continuous(
        breaks = rb_mpl_breaks(),
        expand = count_expand
      ) +
      ggplot2::scale_y_continuous(breaks = rb_mpl_breaks())
  } else {
    p <- p +
      ggplot2::scale_x_continuous(breaks = rb_mpl_breaks()) +
      ggplot2::scale_y_continuous(
        breaks = rb_mpl_breaks(),
        expand = count_expand
      )
  }

  dens_lab <- if (cumulative) "Proportion" else "Density"
  ld <- if (horizontal) {
    list(x = curves$y, y = curves$x)
  } else {
    list(x = curves$x, y = curves$y)
  }
  p <- rb_finish_plot(
    p,
    xlab = if (horizontal) dens_lab else v$names$val,
    ylab = if (horizontal) v$names$val else dens_lab,
    legend = if (isFALSE(legend)) FALSE else "auto",
    legend_data = ld,
    any_legend = hue_present,
    breaks = FALSE
  )
  rb_stat_plot(p, .self, .args, match.call())
}

# Stack / fill KDE curves on a shared grid.
rb_kde_stack <- function(curves, multiple, levels) {
  wide <- split(curves, curves$group)
  grid <- wide[[1]]$x
  mat <- vapply(
    levels,
    function(g) {
      sub <- wide[[g]]
      stats::approx(sub$x, sub$y, grid, rule = 2)$y
    },
    numeric(length(grid))
  )
  cum <- t(apply(mat, 1, cumsum))
  if (multiple == "fill") {
    tot <- cum[, ncol(cum)]
    tot[tot == 0] <- 1e-9
    cum <- cum / tot
  }
  do.call(
    rbind,
    lapply(seq_along(levels), function(i) {
      data.frame(
        group = levels[i],
        x = grid,
        y = cum[, i],
        stringsAsFactors = FALSE
      )
    })
  )
}

# Bivariate KDE contour plot using a scipy-matching 2-D Gaussian KDE and
# iso-proportion contour levels.
rb_kdeplot_bivariate <- function(
  data,
  x,
  y,
  weights,
  bw_method,
  color,
  fill,
  levels,
  thresh,
  bw_adjust,
  gridsize,
  cut,
  legend,
  cmap = NULL,
  ...
) {
  v <- rb_assign_variables(data, x = x, y = y)
  mb <- rb_dist_base(data, v, weights)
  vd <- mb$vd
  dens <- rb_gaussian_kde_2d(
    vd[["x"]],
    vd[["y"]],
    bw_adjust,
    gridsize,
    cut,
    weights = vd[["weights"]],
    bw_method = bw_method
  )
  lev <- rb_iso_proportion_levels(
    dens$z,
    if (length(levels) == 1) levels else levels,
    thresh
  )
  col <- color %||% color_palette(.reaborn_get("palette", "deep"), 1)
  grid_df <- expand.grid(x = dens$x, y = dens$y)
  grid_df$z <- as.vector(dens$z)
  do_fill <- isTRUE(fill)
  p <- ggplot2::ggplot(
    grid_df,
    ggplot2::aes(x = .data$x, y = .data$y, z = .data$z)
  )
  if (do_fill) {
    # seaborn colors filled bivariate KDE through `cmap` when given, and only
    # falls back to a light palette built from `color` when it is not. Resolve
    # cmap with the same machinery heatmap() uses (string name or color list).
    fill_cmap <- if (is.null(cmap)) {
      light_palette(col, as_cmap = TRUE)
    } else if (length(cmap) > 1) {
      blend_palette(cmap, as_cmap = TRUE)
    } else {
      color_palette(cmap, as_cmap = TRUE)
    }
    # Named colors would make scale_fill_manual match by name instead of by the
    # contour bands' order, dropping every fill to na.value; keep it positional.
    fill_cols <- unname(attr(fill_cmap, "colors"))
    p <- p +
      ggplot2::geom_contour_filled(breaks = c(lev, Inf)) +
      ggplot2::scale_fill_manual(
        values = fill_cols[round(seq(40, 256, length.out = length(lev)))],
        guide = "none"
      )
  } else {
    p <- p +
      ggplot2::geom_contour(
        breaks = lev,
        colour = col,
        linewidth = rb_line_default_width()
      )
  }
  p <- p +
    ggplot2::scale_x_continuous(breaks = rb_mpl_breaks()) +
    ggplot2::scale_y_continuous(breaks = rb_mpl_breaks())
  p <- rb_finish_plot(p, xlab = v$names$x, ylab = v$names$y, legend = FALSE)
  p <- reaborn_plot(p, call = match.call())
  # The contour levels are calculated from a single density surface.
  # Repeating these breaks over other populations would mislabel mass.
  attr(p, "rb_refacet") <- function(facet, vars) {
    if (length(vars)) {
      stop(
        "Manual facets are unsupported for bivariate KDE contours.",
        call. = FALSE
      )
    }
    list(plot = p, facet = facet)
  }
  p
}

# 2-D Gaussian KDE matching scipy.stats.gaussian_kde (full covariance).
rb_gaussian_kde_2d <- function(
  x,
  y,
  bw_adjust = 1,
  gridsize = 100,
  cut = 3,
  weights = NULL,
  bw_method = "scott"
) {
  ok <- !is.na(x) & !is.na(y)
  if (!is.null(weights)) {
    ok <- ok & !is.na(weights)
    weights <- weights[ok]
  }
  x <- x[ok]
  y <- y[ok]
  fit <- rb_kde_fit(cbind(x, y), weights, bw_method, bw_adjust)
  H <- fit$H
  Hinv <- solve(H)
  detH <- det(H)
  bwx <- sqrt(H[1, 1])
  bwy <- sqrt(H[2, 2])
  gx <- seq(min(x) - cut * bwx, max(x) + cut * bwx, length.out = gridsize)
  gy <- seq(min(y) - cut * bwy, max(y) + cut * bwy, length.out = gridsize)
  norm <- 1 / (2 * pi * sqrt(detH))
  z <- matrix(0, gridsize, gridsize)
  for (j in seq_len(gridsize)) {
    for (k in seq_len(gridsize)) {
      ddx <- gx[j] - x
      ddy <- gy[k] - y
      m <- Hinv[1, 1] * ddx^2 + 2 * Hinv[1, 2] * ddx * ddy + Hinv[2, 2] * ddy^2
      z[j, k] <- norm * sum(fit$w * exp(-0.5 * m))
    }
  }
  list(x = gx, y = gy, z = z)
}

# Convert iso-proportion levels to density levels, mirroring seaborn's
# _quantile_to_level. An iso-proportion `p` names the contour below which `p` of
# the total mass lies, so the density level encloses `1 - p` of the mass
# (searchsorted(cumsum, 1 - isoprop)). Levels come out ascending in density:
# `p = thresh` is the outermost contour and `p = 1` is the peak. Using `p`
# instead of `1 - p` inverts this, driving the outer level to ~0 so the fill
# floods the whole grid.
rb_iso_proportion_levels <- function(z, levels, thresh = 0.05) {
  if (length(levels) == 1) {
    levels <- seq(thresh, 1, length.out = levels)
  }
  v <- sort(as.vector(z), decreasing = TRUE)
  csum <- cumsum(v) / sum(v)
  vapply(
    levels,
    function(p) {
      idx <- which(csum >= (1 - p))[1]
      if (is.na(idx)) min(v) else v[idx]
    },
    numeric(1)
  )
}

#' Plot an empirical cumulative distribution function
#'
#' Port of `seaborn.ecdfplot`. Returns a [reaborn_plot].
#' Manual ggplot2 facets recompute each curve within its panel.
#'
#' @inheritParams histplot
#' @param stat `"proportion"`, `"count"`, or `"percent"`.
#' @param complementary Plot the complementary ECDF (1 - F).
#' @return A `reaborn_plot`.
#' @param palette Palette for the hue mapping.
#' @param hue_order Order of hue levels.
#' @param hue_norm Normalization for a numeric hue.
#' @param .facet_vars Internal; facet columns forwarded by the figure-level dispatchers (catplot/displot/relplot). Not intended for direct use.
#' @examples
#' penguins <- load_dataset("penguins")
#' ecdfplot(data = penguins, x = "flipper_length_mm", hue = "species")
#'
#' # Complementary ECDF with counts
#' ecdfplot(data = penguins, x = "bill_length_mm", stat = "count", complementary = TRUE)
#' @export
ecdfplot <- function(
  data = NULL,
  x = NULL,
  y = NULL,
  hue = NULL,
  weights = NULL,
  stat = "proportion",
  complementary = FALSE,
  palette = NULL,
  hue_order = NULL,
  hue_norm = NULL,
  legend = TRUE,
  .facet_vars = NULL,
  ...
) {
  .args <- c(as.list(environment()), list(...))
  .self <- sys.function()
  horizontal <- is.null(x) && !is.null(y)
  vvar <- if (horizontal) y else x
  v <- rb_assign_variables(data, val = vvar, hue = hue)
  mb <- rb_dist_base(data, v, weights)
  vd <- mb$vd
  vals <- vd[["val"]]
  wts <- vd[["weights"]] %||% rep(1, length(vals))

  hue_present <- "hue" %in% names(vd)
  if (hue_present) {
    lv <- rb_categorical_order(vd[["hue"]], hue_order)
    groups <- factor(as.character(vd[["hue"]]), levels = lv)
    colors <- stats::setNames(rb_categorical_colors(length(lv), palette), lv)
  } else {
    lv <- "_all"
    groups <- factor(rep("_all", length(vals)))
    colors <- stats::setNames(
      color_palette(.reaborn_get("palette", "deep"), 1),
      lv
    )
  }

  facet_vars <- intersect(.facet_vars %||% character(0), names(mb$base))
  work <- data.frame(.val = vals, .group = groups, stringsAsFactors = FALSE)
  for (fv in facet_vars) {
    work[[fv]] <- mb$base[[fv]]
  }
  combos <- unique(work[c(".group", facet_vars)])
  curves <- do.call(
    rbind,
    lapply(seq_len(nrow(combos)), function(i) {
      sel <- work$.group == combos$.group[i]
      for (fv in facet_vars) {
        sel <- sel & as.character(work[[fv]]) == as.character(combos[i, fv])
      }
      # Sort observation indices so each jump carries its original weight.
      idx <- which(sel)
      if (!length(idx)) {
        return(NULL)
      }
      idx <- idx[order(work$.val[idx])]
      gx <- work$.val[idx]
      yy <- cumsum(wts[idx])
      total <- rb_dist_mass(yy[length(yy)])
      top <- switch(stat, count = total, percent = 100, 1)
      if (stat != "count") {
        yy <- yy / total * top
      }
      if (complementary) {
        yy <- top - yy
      }
      base_y <- if (complementary) top else 0
      row <- data.frame(
        group = combos$.group[i],
        x = c(gx[1], gx),
        y = c(base_y, yy),
        stringsAsFactors = FALSE
      )
      for (fv in facet_vars) {
        row[[fv]] <- combos[i, fv]
      }
      row
    })
  )
  curves$group <- factor(curves$group, levels = lv)

  aes_step <- if (horizontal) {
    ggplot2::aes(
      x = .data$y,
      y = .data$x,
      colour = .data$group,
      group = .data$group
    )
  } else {
    ggplot2::aes(
      x = .data$x,
      y = .data$y,
      colour = .data$group,
      group = .data$group
    )
  }
  p <- ggplot2::ggplot(curves) +
    ggplot2::geom_step(
      aes_step,
      # Keep the path ordered by the observed variable in both orientations.
      orientation = if (horizontal) "y" else "x",
      direction = if (horizontal) "vh" else "hv",
      linewidth = rb_line_default_width(),
      show.legend = hue_present,
      ...
    ) +
    ggplot2::scale_colour_manual(values = colors, name = v$names$hue)
  if (!hue_present) {
    p <- p + ggplot2::guides(colour = "none")
  }

  lab <- switch(
    stat,
    proportion = "Proportion",
    count = "Count",
    percent = "Percent",
    stat
  )
  ld <- if (horizontal) {
    list(x = curves$y, y = curves$x)
  } else {
    list(x = curves$x, y = curves$y)
  }
  p <- rb_finish_plot(
    p,
    xlab = if (horizontal) lab else v$names$val,
    ylab = if (horizontal) v$names$val else lab,
    legend = if (isFALSE(legend)) FALSE else "auto",
    legend_data = ld,
    any_legend = hue_present
  )
  rb_stat_plot(p, .self, .args, match.call())
}

#' Plot marginal rug ticks
#'
#' Port of `seaborn.rugplot`. Draws small ticks at each observation along the
#' relevant axis. Returns a [reaborn_plot] (typically added to another plot, but
#' usable standalone).
#'
#' @inheritParams histplot
#' @param height Tick height as a fraction of the axis (default `0.025`).
#' @param expand_margins Reserved for compatibility.
#' @return A `reaborn_plot`.
#' @param palette Palette for the hue mapping.
#' @param hue_order Order of hue levels.
#' @param hue_norm Normalization for a numeric hue.
#' @examples
#' penguins <- load_dataset("penguins")
#' rugplot(data = penguins, x = "bill_length_mm", y = "bill_depth_mm")
#'
#' # Add a hue semantic to color ticks by group
#' rugplot(data = penguins, x = "bill_length_mm", hue = "species")
#' @export
rugplot <- function(
  data = NULL,
  x = NULL,
  y = NULL,
  hue = NULL,
  height = 0.025,
  expand_margins = TRUE,
  palette = NULL,
  hue_order = NULL,
  hue_norm = NULL,
  legend = TRUE,
  ...
) {
  v <- rb_assign_variables(data, x = x, y = y, hue = hue)
  mb <- rb_make_base(data, v, c("x", "y", "hue"))
  base <- mb$base
  vd <- mb$vd
  hue_present <- "hue" %in% names(vd)

  mapping <- ggplot2::aes()
  if ("x" %in% names(vd)) {
    base$`__x` <- vd$x
    mapping$x <- rlang::sym("__x")
  }
  if ("y" %in% names(vd)) {
    base$`__y` <- vd$y
    mapping$y <- rlang::sym("__y")
  }
  sides <- paste0(
    if ("x" %in% names(vd)) "b" else "",
    if ("y" %in% names(vd)) "l" else ""
  )
  colors <- NULL
  if (hue_present) {
    lv <- rb_categorical_order(vd[["hue"]], hue_order)
    base$`__hue` <- factor(as.character(vd[["hue"]]), levels = lv)
    mapping$colour <- rlang::sym("__hue")
    colors <- stats::setNames(rb_categorical_colors(length(lv), palette), lv)
  }
  rug_args <- list(
    mapping = mapping,
    sides = sides,
    length = grid::unit(height, "npc"),
    ...
  )
  if (!hue_present) {
    rug_args$colour <- color_palette(.reaborn_get("palette", "deep"), 1)
  }
  p <- ggplot2::ggplot(base) + do.call(ggplot2::geom_rug, rug_args)
  if (hue_present) {
    p <- p + ggplot2::scale_colour_manual(values = colors, name = v$names$hue)
  }
  p <- rb_finish_plot(
    p,
    xlab = v$names$x,
    ylab = v$names$y,
    legend = if (isFALSE(legend)) FALSE else "auto"
  )
  reaborn_plot(p, call = match.call())
}

#' Figure-level interface for distribution plots
#'
#' Port of `seaborn.displot`. Draws [histplot] (`kind = "hist"`), [kdeplot]
#' (`kind = "kde"`), or [ecdfplot] (`kind = "ecdf"`) onto a grid of facets.
#' Returns a faceted [reaborn_plot].
#'
#' @inheritParams histplot
#' @param row,col,col_wrap,row_order,col_order Faceting controls.
#' @param kind `"hist"`, `"kde"`, or `"ecdf"`.
#' @param rug Add a marginal rug.
#' @param height,aspect Facet size controls (stored as attributes).
#' @param facet_kws Reserved for compatibility.
#' @return A `reaborn_plot`.
#' @param rug_kws Arguments forwarded to the rug layer when `rug = TRUE`.
#' @examples
#' penguins <- load_dataset("penguins")
#' displot(data = penguins, x = "flipper_length_mm", col = "species")
#' displot(
#'   data = penguins, x = "flipper_length_mm",
#'   hue = "species", col = "sex", kind = "kde"
#' )
#' @export
displot <- function(
  data = NULL,
  x = NULL,
  y = NULL,
  hue = NULL,
  row = NULL,
  col = NULL,
  weights = NULL,
  kind = "hist",
  rug = FALSE,
  rug_kws = NULL,
  palette = NULL,
  hue_order = NULL,
  hue_norm = NULL,
  color = NULL,
  col_wrap = NULL,
  row_order = NULL,
  col_order = NULL,
  legend = TRUE,
  height = 5,
  aspect = 1,
  facet_kws = NULL,
  ...
) {
  inputs <- rb_facet_inputs(
    data,
    row,
    col,
    weights,
    x = x,
    y = y,
    hue = hue,
    row_order = row_order,
    col_order = col_order
  )
  data <- inputs$data
  x <- inputs$x
  y <- inputs$y
  hue <- inputs$hue
  weights <- inputs$weights
  base_fun <- switch(
    kind,
    hist = histplot,
    kde = kdeplot,
    ecdf = ecdfplot,
    stop(sprintf("kind must be 'hist', 'kde', or 'ecdf', not '%s'", kind))
  )
  args <- list(
    data = data,
    x = x,
    y = y,
    hue = hue,
    palette = palette,
    hue_order = hue_order,
    hue_norm = hue_norm,
    legend = legend,
    .facet_vars = c(row, col),
    ...
  )
  args$weights <- weights
  p <- do.call(base_fun, args)
  p <- rb_facet(p, data, row, col, col_wrap, row_order, col_order)
  if (!is.null(row) || !is.null(col)) {
    p <- p + rb_legend_right()
  }
  attr(p, "rb_height") <- height
  attr(p, "rb_aspect") <- aspect
  reaborn_plot(p, call = match.call())
}
