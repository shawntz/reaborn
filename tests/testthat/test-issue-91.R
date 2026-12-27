test_that("pairplot and jointplot share the original hue order after dropping NAs", {
  skip_if_not_installed("patchwork")
  d <- data.frame(
    x = c(NA, 1:6),
    y = c(4:9, 3),
    h = c("B", "A", "B", "A", "B", "A", "B")
  )
  pal <- c("#ff0000", "#0000ff")
  plots <- list(
    pair = pairplot(
      d,
      c("x", "y"),
      hue = "h",
      palette = pal,
      diag_kind = "hist"
    ),
    joint = jointplot(d, "x", "y", hue = "h", palette = pal)
  )
  for (kind in names(plots)) {
    p <- plots[[kind]]
    for (i in c(1, 3, 4)) {
      scale <- ggplot2::ggplot_build(p[[i]])$plot$scales$get_scales("fill")
      expect_equal(scale$map(c("B", "A")), pal)
    }
    dots <- ggplot2::get_layer_data(p[[3]], 1)
    expect_equal(dots$fill, rep(rev(pal), 3))
    for (i in c(1, 4)) {
      bars <- ggplot2::get_layer_data(p[[i]], 1)
      counts <- if (kind == "joint" && i == 4) {
        bars$xmax - bars$xmin
      } else {
        bars$ymax - bars$ymin
      }
      expect_equal(sum(counts[bars$fill == pal[1]]), if (i == 1) 3 else 4)
      expect_equal(sum(counts[bars$fill == pal[2]]), 3)
    }
  }
})

test_that("a missing group keeps its palette slot on KDE and scatter panels", {
  skip_if_not_installed("patchwork")
  d <- data.frame(x = c(NA, NA, 1:4), y = 1:6, g = rep(c("B", "A"), c(2, 4)))
  pal <- c("#892837", "#126477")
  p <- pairplot(d, c("x", "y"), hue = "g", palette = pal)
  expect_equal(unique(ggplot2::get_layer_data(p[[1]], 1)$colour), pal[2])
  expect_equal(ggplot2::get_layer_data(p[[3]], 1)$fill, rep(pal[2], 4))

  groups <- factor(d$g, levels = c("A", "B"))
  p <- jointplot(d, "x", "y", hue = groups, palette = pal)
  expect_equal(ggplot2::get_layer_data(p[[3]], 1)$fill, rep(pal[1], 4))
  scale <- ggplot2::ggplot_build(p[[4]])$plot$scales$get_scales("fill")
  expect_equal(scale$map(c("A", "B")), pal)

  p <- jointplot(d, "x", "y", hue = "g", palette = pal, hue_order = c("A", "B"))
  scale <- ggplot2::ggplot_build(p[[4]])$plot$scales$get_scales("fill")
  expect_equal(scale$map(c("A", "B")), pal)
})
