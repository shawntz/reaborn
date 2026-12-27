test_that("regression panels and bands use the diagonal histogram hue groups", {
  skip_if_not_installed("patchwork")
  d <- data.frame(
    x = rep(1:10, 2),
    y = c(1:10, 29:20),
    h = rep(c("B", "A"), each = 10)
  )
  d <- rbind(d, data.frame(x = 1, y = 1000, h = NA))
  pal <- c("#773311", "#123488")
  set.seed(100)
  pp <- pairplot(
    d,
    c("x", "y"),
    hue = "h",
    kind = "reg",
    diag_kind = "hist",
    palette = pal
  )
  jp <- jointplot(
    d,
    "x",
    "y",
    hue = "h",
    kind = "reg",
    palette = pal,
    seed = 41,
    n_boot = 31
  )
  for (p in list(pp, jp)) {
    hist <- ggplot2::ggplot_build(p[[1]])$plot$scales$get_scales("fill")
    expect_equal(hist$map(c("B", "A")), pal)
  }
  for (model in list(pp[[2]], pp[[3]], jp[[3]])) {
    b <- ggplot2::ggplot_build(model)
    layer <- function(geom) {
      keep <- vapply(
        model$layers,
        function(l) inherits(l$geom, geom),
        logical(1)
      )
      do.call(rbind, b$data[keep])
    }
    lines <- layer("GeomLine")
    bands <- layer("GeomRibbon")
    expect_setequal(unique(lines$colour), pal)
    expect_setequal(unique(bands$fill), pal)
    expected <- ifelse(lines$colour == pal[1], lines$x, 30 - lines$x)
    expect_equal(lines$y, expected)
    expect_equal(bands$x, lines$x)
    expect_equal(bands$fill, lines$colour)
    expect_equal(bands$ymin, expected)
    expect_equal(bands$ymax, expected)
  }
})

test_that("joint regression resamples only the rows in its hue group", {
  skip_if_not_installed("patchwork")
  x <- rep(1:8, 2)
  y <- c((1:8)^2, 8:1)
  h <- rep(c("a", "b"), each = 8)
  jp <- jointplot(
    x = x,
    y = y,
    hue = h,
    kind = "reg",
    ci = 80,
    n_boot = 41,
    seed = 7
  )
  panel <- jp[[3]]
  band <- ggplot2::get_layer_data(panel, 2)
  d <- data.frame(x, y)[h == "a", ]
  set.seed(7)
  boots <- replicate(41, {
    fit <- lm(y ~ x, data = d[sample(nrow(d), replace = TRUE), ])
    unname(predict(fit, data.frame(x = band$x)))
  })
  expect_equal(band$ymin, apply(boots, 1, quantile, 0.1))
  expect_equal(band$ymax, apply(boots, 1, quantile, 0.9))
  expect_warning(
    jointplot(x = x, y = y, hue = h, kind = "hist"),
    "hue.*ignored"
  )
})
