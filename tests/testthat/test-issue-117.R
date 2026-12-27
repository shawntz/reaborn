test_that("replacing a facet recomputes estimates from original observations", {
  d <- data.frame(
    g = "one",
    site = c("A", "A", "B", "C", "C", "C"),
    value = c(1, 3, 4, 8, 11, 13)
  )
  by_site <- ggplot2::facet_wrap(~site)
  pooled <- ggplot2::facet_grid(cols = ggplot2::vars(a = site == "A"))
  for (fn in list(pointplot, barplot)) {
    p <- fn(d, "g", "value", errorbar = "se")
    first <- p + ggplot2::labs(title = "Measurements") + by_site
    q <- first + ggplot2::geom_hline(yintercept = 3) + pooled
    b <- ggplot2::ggplot_build(q)
    z <- q$data
    expect_equal(nrow(z), 2L)
    expect_equal(sort(z$estimate), c(2, 9))
    expect_equal(
      sort(z$ymax - z$estimate),
      sort(c(1, stats::sd(d$value[d$site != "A"]) / 2))
    )
    expect_equal(b$layout$layout$a, c(FALSE, TRUE))
    expect_identical(q$labels$title, "Measurements")
    expect_length(q$layers, length(p$layers) + 1L)
    expect_identical(attr(q, "reaborn_call"), attr(p, "reaborn_call"))
    expect_equal(nrow(first$data), 3L)
    expect_equal(nrow(p$data), 1L)
    removed <- q + ggplot2::facet_null()
    expect_identical(removed$data, p$data)
    expect_length(removed$layers, length(q$layers))
    expect_identical((removed + by_site)$data, first$data)
  }
})

test_that("a replacement wrap normalizes counts in the new panels", {
  d <- data.frame(
    g = c("x", "y", "x", "y", "y", "y"),
    site = c("A", "A", "B", "C", "C", "C")
  )
  p <- countplot(d, "g", stat = "percent") +
    ggplot2::facet_grid(. ~ site, margins = TRUE)
  q <- p + ggplot2::facet_wrap(ggplot2::vars(a = site == "A"))
  b <- ggplot2::ggplot_build(q)
  bars <- b$data[[1]]
  height <- bars$ymax - bars$ymin
  expect_equal(as.numeric(tapply(height, bars$PANEL, sum)), c(100, 100))
  expect_equal(sort(height), c(25, 50, 50, 75))
  expect_equal(nrow((q + ggplot2::facet_null())$data), 2L)
})

test_that("removing a facet restores the original bootstrap draw", {
  d <- data.frame(g = "a", v = 1:12, f = rep(1:3, 4))
  p <- pointplot(d, "g", "v", weights = 12:1, n_boot = 43)
  q <- p + ggplot2::facet_wrap(~f) + ggplot2::facet_null()
  expect_identical(q$data, p$data)
})

test_that("facets nested in lists rebuild in order and keep other components", {
  d <- data.frame(
    g = "x",
    site = c("A", "A", "B", "C", "C", "C"),
    value = c(1, 3, 4, 8, 11, 13)
  )
  p <- pointplot(d, "g", "value", errorbar = NULL)
  raw <- ggplot2::geom_point(
    ggplot2::aes(g, value),
    data = d,
    inherit.aes = FALSE
  )
  q <- p + list(ggplot2::labs(title = "Sites"), raw, ggplot2::facet_wrap(~site))
  expect_equal(ggplot2::get_layer_data(q, 3)$y, c(2, 4, 32 / 3))

  replaced <- q +
    list(
      ggplot2::scale_x_discrete(labels = "Group"),
      list(ggplot2::facet_wrap(~ (site == "A")), ggplot2::theme_bw())
    )
  b <- ggplot2::ggplot_build(replaced)
  expect_equal(b$data[[3]]$y, c(9, 2))
  expect_equal(nrow(b$data[[4]]), nrow(d))
  expect_identical(replaced$labels$title, "Sites")
  expect_equal(b$layout$panel_scales_x[[1]]$get_labels(), "Group")

  removed <- replaced + list(ggplot2::facet_null())
  expect_equal(ggplot2::get_layer_data(removed, 3)$y, 40 / 6)
  expect_length(removed$layers, 4L)
  expect_identical(attr(removed, "reaborn_call"), attr(p, "reaborn_call"))
})
