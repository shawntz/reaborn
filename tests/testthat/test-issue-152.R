test_that("ribbon fills match their numeric hue lines before transparency", {
  d <- expand.grid(time = 1:2, h = 1:3, obs = 1:2)
  d$y <- 100 * d$h + d$time + d$obs
  p <- lineplot(
    d,
    "time",
    "y",
    hue = "h",
    palette = "rocket_r",
    errorbar = "se"
  )
  band <- ggplot2::get_layer_data(p, 1)
  line <- ggplot2::get_layer_data(p, 2)
  z <- merge(
    band[c("group", "x", "ymin", "ymax", "fill", "alpha")],
    line[c("group", "x", "y", "colour")],
    by = c("group", "x")
  )
  expect_equal(nrow(z), 6)
  expect_equal(z$ymin, z$y - 0.5)
  expect_equal(z$ymax, z$y + 0.5)
  expect_equal(z$alpha, rep(0.2, 6))
  expect_equal(z$colour[z$y < 200], rep("#FAEBDD", 2))
  expect_equal(z$colour[z$y > 300], rep("#03051A", 2))
  expect_equal(z$fill, z$colour)
})

test_that("faceted ribbons use the fixed hue normalization of their lines", {
  d <- expand.grid(t = 1:3, h = 1:3, rep = 1:2)
  d <- rbind(
    transform(d[d$h < 3, ], site = "A"),
    transform(d[d$h > 1, ], site = "B")
  )
  d$y <- 100 * d$h + d$t + d$rep
  p <- relplot(
    d,
    "t",
    "y",
    col = "site",
    kind = "line",
    hue = "h",
    palette = "mako",
    hue_norm = c(0, 5),
    errorbar = "se"
  )
  b <- ggplot2::ggplot_build(p)
  band <- b$data[[1]]
  line <- b$data[[2]]
  z <- merge(
    band[c("PANEL", "group", "x", "fill")],
    line,
    by = c("PANEL", "group", "x")
  )
  expect_equal(nrow(z), 12)
  expect_equal(b$plot$scales$get_scales("fill")$get_limits(), c(0, 5))
  expect_equal(z$fill, z$colour)
  expect_equal(length(unique(z$fill[floor(z$y / 100) == 2])), 1)
})

test_that("the line remains the only guide for categorical hue ribbons", {
  d <- expand.grid(t = 1:2, h = c("B", "A"), id = 1:2)
  d$y <- d$t + d$id
  p <- lineplot(
    d,
    "t",
    "y",
    hue = "h",
    errorbar = "se",
    palette = c("#991122", "#113355")
  )
  b <- ggplot2::ggplot_build(p)
  expect_equal(b$data[[1]]$fill, b$data[[2]]$colour)
  expect_equal(b$plot$scales$get_scales("fill")$guide, "none")
  expect_equal(b$plot$scales$get_scales("colour")$aesthetics, "colour")
})
