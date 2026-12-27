test_that("robust residuals and their LOWESS curve use the resistant fit", {
  skip_if_not_installed("MASS")
  d <- data.frame(x = 1:12, y = c(2, 5, 5, 9, 10, 11, 14, 18, 17, 20, 23, 120))
  d <- d[c(8:12, 1:7), ]
  raw <- rbind(d, data.frame(x = c(NA, 13), y = c(1, NA)))
  p <- residplot(raw, "x", "y", robust = TRUE, lowess = TRUE)
  points <- ggplot2::get_layer_data(p, 2)
  curve <- ggplot2::get_layer_data(p, 3)
  expected <- unname(residuals(MASS::rlm(y ~ x, d)))
  smooth <- lowess(d$x, expected, f = 2 / 3)
  expect_equal(points$x, d$x)
  expect_equal(points$y, expected)
  expect_equal(curve$x, smooth$x)
  expect_equal(curve$y, smooth$y)
  expect_gt(max(abs(expected - residuals(lm(y ~ x, d)))), 20)
})

test_that("ordinary and polynomial residuals remain least squares", {
  d <- data.frame(x = 1:6, y = c(1, 2, 5, 6, 11, 16))
  fit <- function(order) {
    ggplot2::get_layer_data(residplot(d, "x", "y", order = order), 2)$y
  }
  expect_equal(fit(1), unname(residuals(lm(y ~ x, d))))
  expect_equal(fit(2), unname(residuals(lm(y ~ x + I(x^2), d))))
  expect_error(residplot(d, "x", "y", robust = TRUE, order = 2), "order")
})
