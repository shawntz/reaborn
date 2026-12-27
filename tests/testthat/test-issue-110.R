test_that("histograms exclude values outside edges and include both endpoints", {
  x <- c(-1, 0, .5, 1, 2, 3)
  edges <- c(0, 1, 2)
  p <- histplot(x = x, bins = 2, binrange = c(0, 2))
  expect_equal(ggplot2::get_layer_data(p, 1)$ymax, c(2, 2))

  p <- histplot(x = x, bins = edges, weights = c(50, 1, 4, 2, 5, 60))
  expect_equal(ggplot2::get_layer_data(p, 1)$ymax, c(5, 7))

  p <- histplot(y = c(x, 1.5), bins = edges, stat = "probability")
  expect_equal(ggplot2::get_layer_data(p, 1)$xmax, c(.4, .6))
})

test_that("2-D histogram cells exclude rows outside either axis", {
  d <- data.frame(
    x = c(0, 1, .5, 2, -1, 3, .5, .5),
    y = c(0, .5, 1, 2, .5, .5, -1, 3),
    w = c(1, 2, 3, 4, 50, 60, 70, 80)
  )
  p <- histplot(d, "x", "y", weights = "w", bins = 0:2, thresh = NULL)
  expect_equal(p$data$z, c(1, 2, 3, 4))
  q <- histplot(
    d,
    "x",
    "y",
    weights = "w",
    bins = 2,
    binrange = c(0, 2),
    stat = "probability",
    thresh = NULL
  )
  expect_equal(q$data$z, c(.1, .2, .3, .4))
})
