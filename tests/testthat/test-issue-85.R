test_that("lmplot fits each row or wrapped column over its own range", {
  d <- data.frame(
    x = c(1:7, 3:9, 50),
    y = c(1:7, 17:11, 500),
    site = rep(c("A", "B", NA), c(7, 7, 1))
  )
  plots <- list(
    lmplot(d, "x", "y", row = "site", ci = NULL),
    lmplot(d, "x", "y", col = "site", col_wrap = 1, ci = NULL)
  )
  for (p in plots) {
    b <- ggplot2::ggplot_build(p)
    labels <- as.character(b$layout$layout$site)
    expect_equal(labels, c("A", "B"))
    expect_equal(nrow(b$data[[1]]), 14)
    z <- b$data[[2]]
    a <- labels[z$PANEL] == "A"
    expect_equal(range(z$x[a]), c(1, 7))
    expect_equal(range(z$x[!a]), c(3, 9))
    expect_equal(z$y, ifelse(a, z$x, 20 - z$x))
  }
  subset <- lmplot(d, "x", "y", col = "site", col_order = "B", ci = NULL)
  only <- ggplot2::get_layer_data(subset, 2)
  expect_equal(only$y, 20 - only$x)
  expect_equal(nrow(only), 100)
})

test_that("lmplot fits and bootstraps panel by hue cells independently", {
  d <- expand.grid(x = 1:8, site = c("A", "B"), grid = 1:2, h = c("M", "N"))
  d$y <- with(
    d,
    (as.integer(h) - 1.5) * x + 20 * grid + as.integer(site) * x^2 / 5
  )
  d$site[1] <- NA
  d$grid[10] <- NA
  palette <- c("#224466", "#882222")
  p <- lmplot(
    d,
    "x",
    "y",
    row = "site",
    col = "grid",
    hue = "h",
    palette = palette,
    row_order = c("B", "A"),
    ci = 80,
    n_boot = 31,
    seed = 41
  )
  b <- ggplot2::ggplot_build(p)
  layout <- b$layout$layout
  expect_equal(as.character(layout$site), c("B", "B", "A", "A"))
  layer <- function(geom) {
    keep <- vapply(p$layers, function(l) inherits(l$geom, geom), logical(1))
    do.call(rbind, b$data[keep])
  }
  lines <- layer("GeomLine")
  bands <- layer("GeomRibbon")
  expect_equal(nrow(lines), 800)
  expect_equal(nrow(bands), 800)
  d <- na.omit(d)
  for (i in 1:4) {
    for (h in 1:2) {
      cell <- d[
        d$site == layout$site[i] &
          d$grid == as.numeric(as.character(layout$grid[i])) &
          as.integer(d$h) == h,
      ]
      z <- lines[lines$PANEL == i & lines$colour == palette[h], ]
      band <- bands[bands$PANEL == i & bands$fill == palette[h], ]
      grid <- seq(min(cell$x), max(cell$x), length.out = 100)
      predict_fit <- function(sample_df) {
        unname(predict(lm(y ~ x, sample_df), data.frame(x = grid)))
      }
      set.seed(41)
      boots <- replicate(
        31,
        predict_fit(cell[sample(nrow(cell), replace = TRUE), ])
      )
      expect_equal(z$x, grid)
      expect_equal(z$y, predict_fit(cell))
      expect_equal(band$x, grid)
      expect_equal(band$ymin, apply(boots, 1, quantile, 0.1))
      expect_equal(band$ymax, apply(boots, 1, quantile, 0.9))
    }
  }
})

test_that("two distinct observations still define a linear fit in one panel", {
  d <- data.frame(
    x = c(1, 4, 5, 1:4),
    y = c(3, 9, 2, 6:9),
    panel = rep(c("two", "one", "many"), c(2, 1, 4))
  )
  b <- ggplot2::ggplot_build(lmplot(d, "x", "y", col = "panel", ci = NULL))
  z <- b$data[[2]]
  key <- b$layout$layout$panel[z$PANEL]
  expect_equal(sum(key == "one"), 0)
  expect_equal(sum(key == "two"), 100)
  two <- z[key == "two", ]
  expect_equal(range(two$x), c(1, 4))
  expect_equal(two$y, 2 * two$x + 1)
  expect_equal(z$y[key == "many"], z$x[key == "many"] + 5)
})
