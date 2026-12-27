test_that("manual line facets recompute estimates and bands from the panel rows", {
  d <- data.frame(
    time = rep(1:3, 4),
    score = c(1, 5, 2, 11, 15, 12, 4, 1, 3, 9, 0, 4),
    arm = rep(c("placebo", "active", "other", "other"), each = 3)
  )
  raw <- ggplot2::geom_point(
    data = d,
    mapping = ggplot2::aes(time, score),
    inherit.aes = FALSE
  )
  p <- lineplot(d, "time", "score", errorbar = "se") + raw
  split <- p + ggplot2::facet_wrap(~arm)
  b <- ggplot2::ggplot_build(split)
  line <- b$data[[2]]
  arm <- b$layout$layout$arm[as.integer(line$PANEL)]
  expected <- aggregate(score ~ arm + time, d, mean)
  idx <- match(paste(arm, line$x), with(expected, paste(arm, time)))
  expect_equal(nrow(line), nrow(expected))
  expect_equal(line$y, expected$score[idx])
  expect_equal(nrow(b$data[[3]]), nrow(d))

  control <- "placebo"
  pooled <- split +
    ggplot2::facet_grid(cols = ggplot2::vars(treated = arm != control))
  b <- ggplot2::ggplot_build(pooled)
  line <- b$data[[2]]
  ribbon <- b$data[[1]]
  expect_equal(nrow(line), 6L)
  expect_equal(nrow(ribbon), 6L)
  for (i in seq_len(nrow(line))) {
    treated <- b$layout$layout$treated[line$PANEL[i]]
    v <- d$score[(d$arm != control) == treated & d$time == line$x[i]]
    expect_equal(line$y[i], mean(v))
    rows <- ribbon$PANEL == line$PANEL[i] & ribbon$x == line$x[i]
    se <- stats::sd(v) / sqrt(length(v))
    expect_equal(ribbon$ymin[rows], mean(v) - se)
    expect_equal(ribbon$ymax[rows], mean(v) + se)
  }
  expect_identical(attr(pooled, "reaborn_call"), attr(p, "reaborn_call"))
  expect_identical((pooled + ggplot2::facet_null())$data, p$data)
})

test_that("line facets retain weight pairs, missing panels and margin rows", {
  d <- data.frame(
    t = rep(1:2, 6),
    v = 1:12,
    estimate = rep(c("x", "y", NA), each = 4)
  )
  weights <- 12:1
  p <- lineplot(d, "t", d$v, weights = weights, errorbar = NULL)
  for (facet in list(
    ggplot2::facet_wrap(~estimate),
    ggplot2::facet_grid(. ~ estimate, margins = TRUE)
  )) {
    b <- ggplot2::ggplot_build(p + facet)
    z <- b$data[[1]]
    labs <- as.character(b$layout$layout$estimate)
    expect_equal(nrow(z), 2L * length(labs))
    expect_true(anyNA(labs))
    for (i in seq_len(nrow(z))) {
      panel <- labs[z$PANEL[i]]
      idx <- d$t == z$x[i] & (d$estimate %in% panel | panel %in% "(all)")
      expect_equal(z$y[i], weighted.mean(d$v[idx], weights[idx]))
    }
  }
})

test_that("unaggregated lines stay in their own manual panels", {
  d <- data.frame(t = rep(1:2, 4), v = 1:8, site = rep(c("s", "t"), each = 4))
  p <- lineplot(d, "t", "v", units = rep(1:4, each = 2), estimator = NULL)
  z <- ggplot2::get_layer_data(p + ggplot2::facet_wrap(~site), 1)
  expect_equal(as.integer(z$PANEL), rep(1:2, each = 4))
  expect_equal(z$y, 1:8)
})
