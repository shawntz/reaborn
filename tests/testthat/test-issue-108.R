test_that("cumulative histograms integrate mass across unequal widths", {
  d <- data.frame(
    x = c(.5, 1.5, 4, .5, 5),
    g = c("a", "a", "a", "b", "b"),
    w = c(1, 3, 2, 1, 3)
  )
  steps <- function(stat, shared) {
    p <- histplot(
      d,
      "x",
      hue = "g",
      weights = "w",
      bins = c(0, 2, 6),
      stat = stat,
      cumulative = TRUE,
      common_norm = shared
    )
    ggplot2::get_layer_data(p, 1)$ymax
  }
  for (s in c("count", "frequency")) {
    expect_equal(steps(s, FALSE), c(4, 6, 1, 4))
  }
  for (s in c("density", "probability", "proportion")) {
    expect_equal(steps(s, FALSE), c(4 / 6, 1, 1 / 4, 1))
    expect_equal(steps(s, TRUE), c(.4, .6, .1, .4))
  }
  expect_equal(steps("percent", FALSE), c(4 / 6, 1, 1 / 4, 1) * 100)
})

test_that("cumulative 2-D histograms retain singleton and rectangular dimensions", {
  for (nx in 1:2) {
    for (ny in c(1, 3)) {
      d <- expand.grid(x = seq_len(nx), y = seq_len(ny))
      d$w <- seq_len(nrow(d))
      p <- histplot(
        d,
        "x",
        "y",
        weights = "w",
        discrete = TRUE,
        cumulative = TRUE,
        stat = "density"
      )
      expected <- vapply(
        seq_len(nrow(d)),
        function(i) {
          sum(d$w[d$x <= d$x[i] & d$y <= d$y[i]]) / sum(d$w)
        },
        numeric(1)
      )
      expect_equal(p$data$z, expected)
    }
  }
  p <- histplot(x = c(0, 1), y = c(0, 1), bins = 1, cumulative = TRUE)
  expect_equal(p$data$z, 2)
})
