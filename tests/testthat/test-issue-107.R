test_that("weighted KDE uses effective sample size and weighted sample variance", {
  d <- data.frame(x = c(0, 2, 6, NA, 20), w = c(8, 1, 1, 50, NA))
  x <- d$x[1:3]
  a <- c(.8, .1, .1)
  n_eff <- 1 / sum(a^2)
  variance <- sum(a * (x - sum(a * x))^2) / (1 - sum(a^2))
  bw <- n_eff^(-1 / 5) * sqrt(variance)
  grid <- 0:6
  p <- kdeplot(d, "x", weights = "w", gridsize = 7, cut = 0)
  z <- ggplot2::get_layer_data(p, 1)
  expect_equal(z$x, grid)
  expect_equal(
    z$y,
    vapply(grid, function(g) sum(a * dnorm(g, x, bw)), numeric(1))
  )
  q <- kdeplot(y = d$x, weights = d$w, gridsize = 7, cut = 0)
  expect_equal(ggplot2::get_layer_data(q, 1)$y, grid)
  expect_equal(ggplot2::get_layer_data(q, 1)$x, z$y)
  f <- kdeplot(
    d,
    "x",
    weights = d$w * 10,
    cumulative = TRUE,
    gridsize = 7,
    cut = 0
  )
  expect_equal(
    f$data$y,
    vapply(grid, function(g) sum(a * pnorm(g, x, bw)), numeric(1))
  )
  expect_equal(kdeplot(x = x, weights = rep(2, 3))$data, kdeplot(x = x)$data)
})

test_that("weighted bivariate KDE matches an independently calculated mixture", {
  d <- data.frame(
    x = c(0, 1, 0, 2, 20, NA),
    y = c(0, 0, 1, 3, 20, 30),
    w = c(7, 1, 1, 1, NA, 5)
  )
  xy <- as.matrix(d[1:4, c("x", "y")])
  w <- c(.7, .1, .1, .1)
  centered <- sweep(xy, 2, colSums(xy * w))
  cov <- crossprod(centered * sqrt(w)) / (1 - sum(w^2))
  for (method in list("scott", .55)) {
    p <- kdeplot(
      d,
      "x",
      "y",
      weights = "w",
      gridsize = 11,
      cut = 0,
      bw_method = method
    )
    scale <- if (is.numeric(method)) method else sum(w^2)^(1 / 6)
    H <- cov * scale^2
    expected <- vapply(
      seq_len(nrow(p$data)),
      function(i) {
        dist2 <- mahalanobis(xy, c(p$data$x[i], p$data$y[i]), H)
        sum(w * exp(-dist2 / 2)) / (2 * pi * sqrt(det(H)))
      },
      numeric(1)
    )
    expect_equal(range(p$data$x), c(0, 2))
    expect_equal(range(p$data$y), c(0, 3))
    expect_equal(p$data$z, expected, tolerance = 1e-10)
  }
  x <- d$x[1:4]
  y <- d$y[1:4]
  expect_equal(
    kdeplot(x = x, y = y, weights = rep(1, 4), gridsize = 11)$data,
    kdeplot(x = x, y = y, gridsize = 11)$data
  )
})

test_that("KDE common normalization preserves group mass through facets", {
  d <- data.frame(
    x = c(0, 1, 2, 3, 4, 5, 6),
    g = c("a", "a", "a", "b", "b", "a", "a"),
    panel = c("L", "L", NA, "L", "L", "R", "R"),
    w = c(1, 2, 100, 3, 1, 2, 1)
  )
  for (common in c(FALSE, TRUE)) {
    for (cdf in c(FALSE, TRUE)) {
      p <- displot(
        d,
        "x",
        kind = "kde",
        col = "panel",
        hue = "g",
        weights = d$w,
        cut = 10,
        common_norm = common,
        cumulative = cdf
      )
      groups <- split(p$data, paste0(p$data$panel, p$data$group))
      areas <- vapply(
        groups,
        function(g) {
          if (cdf) {
            return(max(g$y))
          }
          sum(diff(g$x) * (head(g$y, -1) + tail(g$y, -1)) / 2)
        },
        numeric(1)
      )
      expected <- if (common) {
        c(La = .3, Lb = .4, Ra = .3)
      } else {
        c(La = 1, Lb = 1, Ra = 1)
      }
      expect_equal(areas, expected, tolerance = 1e-6)
    }
  }
})

test_that("KDE rejects invalid or singular weight combinations", {
  for (w in list(c(0, 0, 0), c(0, 1, 0), c(-1, 1, 1), c(1, 1, Inf), 1)) {
    expect_error(kdeplot(x = 1:3, weights = w), "weight")
  }
  expect_error(kdeplot(x = 1:3, y = c(1, 3, 2), weights = c(1, 0, 1)), "weight")
  expect_error(
    kdeplot(x = 1:3, y = c(1, 3, 2), weights = 1:3, cumulative = TRUE),
    "cumulative"
  )
})

test_that("weighted KDE reports unavailable methods and displays", {
  expect_error(kdeplot(x = 1:3, weights = 1:3, multiple = "stack"), "layer")
  expect_error(
    kdeplot(x = 1:3, weights = 1:3, bw_method = "unknown"),
    "bandwidth"
  )
  expect_error(kdeplot(x = 1:3, y = 1:3, weights = 1:3), "singular")
  d <- data.frame(x = 1:4, y = c(1, 3, 2, 1), h = c("a", "a", "b", NA))
  expect_warning(
    p <- kdeplot(d, "x", "y", hue = "h", weights = 1:4, gridsize = 12),
    "hue.*ignored"
  )
  expect_equal(p$data, kdeplot(d, "x", "y", weights = 1:4, gridsize = 12)$data)
})

test_that("unweighted cumulative KDE endpoints reflect group sizes", {
  p <- kdeplot(
    x = 1:6,
    hue = rep(c("a", "b"), c(2, 4)),
    cumulative = TRUE,
    common_norm = TRUE,
    cut = 10
  )
  expect_equal(as.numeric(tapply(p$data$y, p$data$group, max)), c(1 / 3, 2 / 3))
})
