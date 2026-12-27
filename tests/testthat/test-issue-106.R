test_that("weighted ECDF steps follow complete pairs sorted by value", {
  d <- data.frame(x = c(10, 0, 10, NA, 1, 4), w = c(4, 1, 5, 90, NA, 0))
  for (s in c("proportion", "count", "percent")) {
    top <- switch(s, proportion = 1, count = 10, percent = 100)
    for (reverse in c(FALSE, TRUE)) {
      p <- ecdfplot(
        d,
        x = "x",
        weights = "w",
        stat = s,
        complementary = reverse
      )
      q <- displot(
        d,
        x = "x",
        weights = d$w,
        kind = "ecdf",
        stat = s,
        complementary = reverse
      )
      z <- ggplot2::get_layer_data(p, 1)
      target <- c(0, .1, .1, .5, 1)
      if (reverse) {
        target <- 1 - target
      }
      expect_equal(z$x, c(0, 0, 4, 10, 10))
      expect_equal(z$y, top * target)
      expect_equal(ggplot2::get_layer_data(q, 1)$y, top * target)
    }
  }
})

test_that("weighted ECDFs normalize by hue and facet after filtering", {
  d <- data.frame(
    site = c("a", "a", NA, "a", "a", "b", "b"),
    arm = c("A", "A", "A", "B", "B", "A", "A"),
    value = c(1, 0, 2, 1, 0, 1, 0),
    w = c(3, 1, 40, 1, 2, 1, 4)
  )
  p <- displot(
    d,
    x = d$value,
    hue = d$arm,
    col = "site",
    weights = d$w,
    palette = c("#121212", "#343434"),
    kind = "ecdf"
  )
  b <- ggplot2::ggplot_build(p)
  z <- b$data[[1]]
  first <- z[z$x == 0 & z$y > 0, ]
  panels <- b$layout$layout
  site <- panels$site[match(first$PANEL, panels$PANEL)]
  arm <- c("A", "B")[match(first$colour, c("#121212", "#343434"))]
  key <- paste0(site, arm)
  want <- c(aA = 1 / 4, aB = 2 / 3, bA = 4 / 5)
  expect_setequal(key, names(want))
  expect_equal(first$y, unname(want[key]))
})

test_that("horizontal ECDFs hold their weighted values between observations", {
  for (reverse in c(FALSE, TRUE)) {
    p <- ecdfplot(y = 1:3, weights = c(1, 2, 7), complementary = reverse)
    panel <- ggplot2::ggplot_build(p)$layout$panel_params[[1]]
    g <- ggplot2::get_layer_grob(p, 1)[[1]]
    decode <- function(u, r) as.numeric(u) * diff(r) + r[1]
    x <- decode(g$x, panel$x.range)
    y <- decode(g$y, panel$y.range)
    expect_equal(x[which(diff(y) > .5)], if (reverse) c(.9, .7) else c(.1, .3))
  }
  expect_error(ecdfplot(x = 1:3, weights = c(0, 0, 0)), "positive")
  expect_error(ecdfplot(x = 1:3, weights = 1), "length")
})
