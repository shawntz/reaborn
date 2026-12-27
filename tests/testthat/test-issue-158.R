test_that("manual facets refit trends, bands and residuals beside raw layers", {
  d <- data.frame(
    t = rep(1:7, 2),
    v = c(1:7, 19:13),
    arm = rep(c("A", "B"), each = 7)
  )
  pts <- ggplot2::geom_point(
    data = d,
    mapping = ggplot2::aes(t, v),
    inherit.aes = FALSE
  )
  f <- ggplot2::facet_wrap(~arm)
  p <- regplot(d, "t", "v", seed = 42, n_boot = 101)
  original <- p$layers[[3]]$data
  q <- p + pts + f
  b <- ggplot2::ggplot_build(q)
  z <- b$data[[3]]
  band <- b$data[[2]]
  expected <- ifelse(b$layout$layout$arm[z$PANEL] == "A", z$x, 20 - z$x)
  expect_equal(z$y, expected)
  expect_equal(band$ymin, expected)
  expect_equal(band$ymax, expected)
  expect_equal(nrow(b$data[[1]]), nrow(d))
  expect_equal(nrow(b$data[[4]]), nrow(d))
  expect_identical(p$layers[[3]]$data, original)
  expect_identical(attr(q, "reaborn_call"), attr(p, "reaborn_call"))
  expect_identical((q + ggplot2::facet_null())$layers[[3]]$data, original)

  r <- residplot(d, "t", d$v, lowess = TRUE) + pts + f
  b <- ggplot2::ggplot_build(r)
  expect_equal(b$data[[2]]$y, rep(0, nrow(d)), tolerance = 1e-10)
  expect_equal(b$data[[3]]$y, rep(0, nrow(d)), tolerance = 1e-10)
  expect_equal(nrow(b$data[[1]]), 2L)
})

test_that("distributions and histogram overlays use only the observed panel", {
  d <- data.frame(
    t = rep(1:3, 2),
    v = c(1:3, 19:17),
    arm = rep(c("A", "B"), each = 3)
  )
  pts <- ggplot2::geom_point(
    data = d,
    mapping = ggplot2::aes(v, t),
    inherit.aes = FALSE
  )
  f <- ggplot2::facet_wrap(~arm)
  p <- histplot(d, "v", bins = c(0, 10, 20), kde = TRUE)
  q <- p + pts + f
  z <- ggplot2::get_layer_data(q, 1)
  expect_equal(z$ymax, c(3, 0, 0, 3))
  overlay <- ggplot2::get_layer_data(q, 2)
  expect_equal(as.numeric(tapply(overlay$x, overlay$PANEL, mean)), c(2, 18))
  expect_equal(mean(p$layers[[2]]$data$x), 10)
  for (p in list(ecdfplot(d, "v"), kdeplot(d, "v", cut = 0))) {
    b <- ggplot2::ggplot_build(p + pts + f)
    z <- b$data[[1]]
    for (i in 1:2) {
      v <- d$v[d$arm == b$layout$layout$arm[i]]
      expect_equal(range(z$x[z$PANEL == i]), range(v))
    }
  }
})

test_that("panel summaries handle computed keys, missing keys and repeated fits", {
  d <- data.frame(
    x = 1:12,
    value = (1:12)^2,
    grid = rep(c("a", "b", NA), each = 4)
  )
  p <- regplot(d, d$x, "value", ci = NULL)
  first <- p + ggplot2::facet_wrap(~grid)
  f <- ggplot2::facet_grid(. ~ (grid == "a"), margins = TRUE)
  for (q in list(first, first + f)) {
    b <- ggplot2::ggplot_build(q)
    z <- b$data[[2]]
    expect_equal(
      nrow(b$layout$layout),
      if (inherits(q$facet, "FacetGrid")) 4L else 3L
    )
    for (i in seq_len(nrow(b$layout$layout))) {
      pts <- b$data[[1]][b$data[[1]]$PANEL == i, ]
      line <- z[z$PANEL == i, ]
      fit <- stats::lm(y ~ x, pts)
      expect_equal(line$y, unname(stats::predict(fit, data.frame(x = line$x))))
    }
  }
  d$group <- d$grid
  p <- histplot(d, d$value, weights = 12:1, bins = c(0, 200))
  z <- ggplot2::get_layer_data(p + ggplot2::facet_wrap(~group), 1)
  expect_equal(z$ymax, c(42, 26, 10))
})

test_that("a missing panel cannot corrupt the other fits or curves", {
  d <- data.frame(
    x = rep(1:4, 2),
    v = c(2, 6, 4, 8, rep(NA, 4)),
    f = rep(c("valid", "empty"), each = 4)
  )
  for (p in list(
    regplot(d, "x", "v", ci = NULL),
    residplot(d, "x", "v"),
    kdeplot(d, "v"),
    ecdfplot(d, "v")
  )) {
    q <- p + ggplot2::facet_wrap(~f)
    expect_equal(nrow(q$data), nrow(p$data))
    expect_no_error(ggplot2::ggplotGrob(q))
  }
})

test_that("bivariate histograms use their own panel cells and common scales", {
  d <- data.frame(
    x = c(1, 1, 2, 2, 2, 1),
    y = c(1, 1, 2, 2, 1, 2),
    z = rep(c(1, NA), each = 3)
  )
  f <- ggplot2::facet_wrap(~z)
  p <- histplot(d, "x", "y", bins = c(.5, 1.5, 2.5), thresh = NULL)
  b <- ggplot2::ggplot_build(p + f)
  expect_equal(nrow(b$data[[1]]), 8L)
  expect_equal(sort((p + f)$data$z), c(0, 0, 0, 1, 1, 1, 1, 2))
  expect_error(kdeplot(d, "x", "y", gridsize = 10) + f, "bivariate KDE")
})

test_that("hue assignments, vector weights and manual layers survive refitting", {
  d <- data.frame(
    f = rep(c("left", "right"), each = 4),
    v = 1:8,
    h = c("a", "a", "b", "b", "b", "a", "a", "a")
  )
  p <- histplot(
    d,
    d$v,
    bins = c(0, 9),
    weights = 1:8,
    hue = d$h,
    stat = "count",
    palette = c("red", "blue")
  )
  q <- p +
    ggplot2::geom_hline(yintercept = 50) +
    ggplot2::facet_wrap(ggplot2::vars(side = f)) +
    ggplot2::labs(title = "Panels")
  b <- ggplot2::ggplot_build(q)
  z <- b$data[[1]]
  expect_equal(z$ymax[z$fill == "red"], c(3, 21))
  expect_equal(z$ymax[z$fill == "blue"], c(7, 5))
  expect_equal(b$data[[2]]$yintercept, c(50, 50))
  expect_identical(q$labels$title, "Panels")
})
