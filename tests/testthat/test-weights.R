# Inspect rendered coordinates, regardless of where a layer appears in the plot.
wt_layer <- function(b, geom) {
  hit <- vapply(b$plot$layers, function(l) inherits(l$geom, geom), logical(1))
  expect_equal(sum(hit), 1, info = geom)
  b$data[[which(hit)]]
}

wt_plots <- function(...) {
  list(
    point = pointplot(...),
    bar = reaborn::barplot(...),
    cat_point = catplot(..., kind = "point"),
    cat_bar = catplot(..., kind = "bar"),
    line = lineplot(...),
    rel_line = relplot(..., kind = "line")
  )
}

wt_geoms <- c(
  point = "GeomPoint",
  bar = "GeomCol",
  cat_point = "GeomPoint",
  cat_bar = "GeomCol",
  line = "GeomLine",
  rel_line = "GeomLine"
)

# Uniform row resampling, independently of the package's bootstrap helpers.
wt_ci <- function(y, w, seed, n_boot, level = 95) {
  keep <- complete.cases(y, w)
  y <- y[keep]
  w <- w[keep]
  set.seed(seed)
  means <- replicate(n_boot, {
    i <- sample(seq_along(y), replace = TRUE)
    weighted.mean(y[i], w[i])
  })
  tail <- (1 - level / 100) / 2
  quantile(means, c(tail, 1 - tail), names = FALSE, na.rm = TRUE)
}

test_that("all six estimate paths use named weights and honor NULL intervals", {
  d <- data.frame(cell = "A", value = c(0, 10), w = c(1, 9))
  plots <- wt_plots(d, "cell", "value", weights = "w", errorbar = NULL)
  for (kind in names(plots)) {
    b <- ggplot2::ggplot_build(plots[[kind]])
    expect_equal(wt_layer(b, wt_geoms[[kind]])$y, 9, info = kind)
    for (l in b$plot$layers) {
      if (inherits(l$geom, "GeomErrorbar")) {
        e <- wt_layer(b, "GeomErrorbar")
        expect_true(all(is.na(c(e$ymin, e$ymax))), info = kind)
      }
      expect_false(inherits(l$geom, "GeomRibbon"), info = kind)
    }
  }
})

test_that("weighted CIs resample complete pairs at the requested level", {
  d <- data.frame(
    cell = 1,
    value = c(-2, 30, 4, 8, 35, 13, NA, 9),
    w = c(3, NA, 6, 2, 1, 0.5, 80, 9)
  )
  want <- with(na.omit(d), weighted.mean(value, w))
  ci <- wt_ci(d$value, d$w, seed = 41, n_boot = 137, level = 73)
  plots <- wt_plots(
    d,
    "cell",
    "value",
    weights = d$w,
    seed = 41,
    n_boot = 137,
    errorbar = list("ci", 73)
  )
  for (kind in names(plots)) {
    b <- ggplot2::ggplot_build(plots[[kind]])
    expect_equal(wt_layer(b, wt_geoms[[kind]])$y, want, info = kind)
    band <- wt_geoms[[kind]] == "GeomLine"
    e <- wt_layer(b, if (band) "GeomRibbon" else "GeomErrorbar")
    expect_equal(c(e$ymin, e$ymax), ci, info = kind)
  }
})

test_that("horizontal estimates use the weighted mean and default CI", {
  d <- data.frame(cell = "A", value = c(1, 2, 4, 17, 8), w = c(3, 1, 6, 2, 9))
  ci <- wt_ci(d$value, d$w, seed = 23, n_boot = 121)
  for (plotter in list(pointplot, reaborn::barplot)) {
    p <- plotter(d, "value", "cell", weights = "w", seed = 23, n_boot = 121)
    b <- ggplot2::ggplot_build(p)
    geom <- if (identical(plotter, pointplot)) "GeomPoint" else "GeomCol"
    expect_equal(wt_layer(b, geom)$x, weighted.mean(d$value, d$w))
    e <- wt_layer(b, "GeomErrorbar")
    expect_equal(c(e$xmin, e$xmax), ci)
  }
  p <- lineplot(
    x = d$value,
    y = rep(1, nrow(d)),
    orient = "y",
    weights = d$w,
    seed = 23,
    n_boot = 121
  )
  b <- ggplot2::ggplot_build(p)
  expect_equal(wt_layer(b, "GeomLine")$x, weighted.mean(d$value, d$w))
  e <- wt_layer(b, "GeomRibbon")
  expect_equal(c(e$xmin, e$xmax), ci)
})

test_that("seeded line intervals repeat and equal weights match unweighted", {
  x <- rep(2:1, 6)
  y <- c(8, 7, 1, 3, 6, 20, 0, 2, 4, 6, 3, 19)
  draw <- function(w) {
    p <- sns.lineplot(x = x, y = y, weights = w, errorbar = "ci", seed = 5)
    b <- ggplot2::ggplot_build(p)
    list(
      line = wt_layer(b, "GeomLine")[c("x", "y")],
      band = wt_layer(b, "GeomRibbon")[c("x", "ymin", "ymax")]
    )
  }
  expect_equal(draw(rep(3, length(y))), draw(NULL))
  w <- seq_along(y)
  a <- draw(w)
  expect_equal(draw(w), a)
  for (i in 1:2) {
    expect_equal(a$line$y[a$line$x == i], weighted.mean(y[x == i], w[x == i]))
    e <- a$band[a$band$x == i, ]
    expect_equal(c(e$ymin, e$ymax), wt_ci(y[x == i], w[x == i], 5, 1000))
  }
})

test_that("figure-level facet filtering keeps vectors aligned to original rows", {
  d <- expand.grid(
    step = 2:1,
    region = c("east", "west"),
    day = c("AM", "PM"),
    arm = c("case", "control"),
    rep = 1:2
  )
  d$value <- seq_len(nrow(d))^2
  d$w <- c(16:1, 1:16)
  d$day[3] <- d$region[6] <- NA
  d$value[4] <- d$w[8] <- NA
  clean <- na.omit(d)
  groups <- with(clean, paste(day, region, step, arm))
  want <- vapply(
    split(clean, groups),
    function(g) {
      weighted.mean(g$value, g$w)
    },
    numeric(1)
  )

  palette <- c("#122134", "#674321")
  plots <- list(
    GeomPoint = catplot(
      d,
      "step",
      "value",
      kind = "point",
      row = "day",
      col = "region",
      hue = "arm",
      palette = palette,
      order = 2:1,
      weights = d$w,
      errorbar = NULL
    ),
    GeomLine = relplot(
      d,
      d$step,
      d$value,
      kind = "line",
      row = "day",
      col = "region",
      hue = d$arm,
      palette = palette,
      weights = d$w,
      errorbar = NULL
    )
  )
  for (geom in names(plots)) {
    b <- ggplot2::ggplot_build(plots[[geom]])
    z <- wt_layer(b, geom)
    layout <- b$layout$layout
    panel <- layout[match(z$PANEL, layout$PANEL), ]
    step <- if (geom == "GeomPoint") {
      b$layout$panel_scales_x[[1]]$get_labels()[as.integer(z$x)]
    } else {
      z$x
    }
    arm <- levels(d$arm)[match(z$colour, palette)]
    key <- paste(panel$day, panel$region, step, arm)
    expect_equal(sort(key), names(want))
    expect_equal(z$y, unname(want[key]))
  }
  # Even a vector matching the reduced row count is invalid.
  expect_error(
    catplot(d, "step", "value", row = "day", kind = "bar", weights = d$w[-1]),
    "length"
  )
})

test_that("zero draws, singletons and empty groups never use fallback means", {
  d <- data.frame(
    cell = c("a", "a", "b", "b", "c", "c"),
    y = c(10, 1, 9, NA, NA, 5),
    w = c(0, 2, 3, 4, 1, NA)
  )
  p <- pointplot(d, "cell", "y", weights = "w", seed = 1, n_boot = 50)
  b <- ggplot2::ggplot_build(p)
  expect_equal(b$layout$panel_scales_x[[1]]$get_labels(), c("a", "b"))
  expect_equal(wt_layer(b, "GeomPoint")$y, c(1, 9))
  e <- wt_layer(b, "GeomErrorbar")
  expect_equal(e$ymin, c(1, NA))
  expect_equal(e$ymax, c(1, NA))

  # The only bootstrap sample at seed 2 selects the zero weight twice.
  p <- pointplot(d[1:2, ], "cell", "y", weights = "w", seed = 2, n_boot = 1)
  expect_true(all(is.na(p$data[c("ymin", "ymax")])))
  empty <- lineplot(x = 1:2, y = c(NA, 5), weights = c(1, NA))
  expect_equal(nrow(wt_layer(ggplot2::ggplot_build(empty), "GeomLine")), 0)
  d$w[3] <- 0
  expect_error(pointplot(d, "cell", "y", weights = "w"), "positive")
})

test_that("weights must be a valid column or an exactly aligned numeric vector", {
  d <- data.frame(x = c(1, 1, 2, 2), y = 1:4, g = "g")
  for (w in list("unknown", "g", c(1, 2, 3, Inf), c(1, 2, -1, 4))) {
    expect_error(pointplot(d, "x", "y", weights = w), "weight")
  }
  for (w in list(1, 1:2, 1:5)) {
    expect_error(lineplot(d, "x", "y", weights = w), "length")
    expect_error(pointplot(x = d$x, y = d$y, weights = w), "length")
  }
})

test_that("unsupported weighted statistics and unaggregated paths fail clearly", {
  d <- data.frame(x = c(1, 1, 2, 2), y = 1:4, w = 4:1)
  for (est in list("median", median, NULL)) {
    expect_error(
      catplot(d, "x", "y", kind = "bar", weights = "w", estimator = est),
      "estimator|mean"
    )
  }
  for (eb in list("se", "sd", "pi", list("pi", 90), list("ci", 105), range)) {
    expect_error(
      lineplot(d, "x", "y", weights = "w", errorbar = eb),
      "errorbar"
    )
  }
  expect_error(pointplot(d, "x", "y", weights = "w", n_boot = 0), "n_boot")
  expect_error(
    lineplot(d, "x", "y", weights = "w", estimator = NULL),
    "mean|estimator"
  )
  expect_error(lineplot(d, "x", "y", weights = "w", units = "x"), "units")
  expect_error(pointplot(d, "x", "y", weights = "w", units = "x"), "units")
  expect_error(catplot(d, "x", kind = "count", weights = "w"), "weight")
  expect_error(relplot(d, "x", "y", kind = "scatter", weights = "w"), "weight")
})

test_that("an entirely missing response leaves panels without estimates", {
  d <- data.frame(x = 1:4, y = c(NA, 1), w = c(1, NA), site = c("B", "A"))
  plots <- list(
    GeomLine = relplot(d, "x", "y", kind = "line", weights = "w", col = "site"),
    GeomCol = catplot(d, "x", "y", kind = "bar", weights = "w", col = "site"),
    GeomPoint = pointplot(d, "x", "y", weights = "w") +
      ggplot2::facet_wrap(ggplot2::vars(site = factor(site, c("B", "A"))))
  )
  for (geom in names(plots)) {
    b <- ggplot2::ggplot_build(plots[[geom]])
    expect_equal(as.character(b$layout$layout$site), c("B", "A"))
    expect_equal(nrow(wt_layer(b, geom)), 0)
  }
})
