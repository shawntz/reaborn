test_that("weighted histograms normalize the mass that enters the bins", {
  d <- data.frame(x = c(0, 1, NA, 2, 4), w = c(1, 9, 40, NA, 100))
  heights <- function(stat, w = "w") {
    p <- histplot(d, "x", weights = w, bins = c(0, 1, 3), stat = stat)
    z <- ggplot2::get_layer_data(p, 1)
    z$ymax - z$ymin
  }
  expect_equal(heights("count"), c(1, 9))
  expect_equal(heights("frequency"), c(1, 4.5))
  expect_equal(heights("probability"), c(.1, .9))
  expect_equal(heights("proportion", d$w * 3), c(.1, .9))
  expect_equal(heights("percent"), c(10, 90))
  expect_equal(heights("density"), c(.1, .45))
})

test_that("displot uses aligned weights for shared and independent normalization", {
  d <- data.frame(
    x = c(0, 1, 0, 1, 0, 1, 0),
    w = c(1, 3, 20, 2, 4, 6, 4),
    arm = c("a", "a", "a", "b", "b", "a", "a"),
    site = c("A", "A", NA, "A", "A", "B", "B")
  )
  heights <- function(shared, w) {
    p <- displot(
      d,
      "x",
      weights = w,
      col = "site",
      hue = "arm",
      bins = c(0, 1, 2),
      stat = "probability",
      common_norm = shared
    )
    z <- ggplot2::get_layer_data(p, 1)
    z$ymax - z$ymin
  }
  expect_equal(heights(TRUE, "w"), c(1, 3, 4, 2, 4, 6) / 20)
  expect_equal(heights(TRUE, d$w), heights(TRUE, "w"))
  expect_equal(heights(FALSE, d$w), c(1 / 4, 3 / 4, 4 / 6, 2 / 6, .4, .6))
  expect_error(heights(FALSE, d$w[-1]), "length")
})

test_that("invalid histogram weights and undefined probabilities fail clearly", {
  for (w in list(c(0, 0), c(1, -1), c(1, Inf), 1)) {
    expect_error(
      histplot(x = c(0, 1), bins = 2, weights = w, stat = "density"),
      "weight|mass"
    )
  }
  expect_error(
    histplot(x = 1:2, y = 2:1, weights = c(0, 0), bins = 2, stat = "percent"),
    "weight|mass"
  )
})
