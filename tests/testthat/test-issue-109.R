test_that("histograms stack and fill by panel and bin", {
  d <- data.frame(
    row = c("N", "N", "N", "N", "N", "S", "S", "S"),
    site = c("A", "A", "B", "B", "B", "A", "A", "B"),
    arm = c("X", "Y", "X", "Y", "Y", "X", "X", "Y"),
    x = c(.5, .5, .5, .5, .5, .5, 1.5, .5),
    w = c(1, 3, 5, 1, 2, 6, 3, 7)
  )
  for (mode in c("stack", "fill")) {
    p <- displot(
      d,
      "x",
      hue = "arm",
      row = "row",
      col = "site",
      bins = 0:2,
      weights = "w",
      multiple = mode,
      palette = c("#112233", "#445566")
    )
    b <- ggplot2::ggplot_build(p)
    z <- b$data[[1]]
    layout <- b$layout$layout
    labels <- layout[match(z$PANEL, layout$PANEL), ]
    for (i in seq_len(nrow(z))) {
      in_bin <- d$row == labels$row[i] &
        d$site == labels$site[i] &
        d$x >= z$xmin[i] &
        d$x < z$xmax[i]
      counts <- c(
        sum(d$w[in_bin & d$arm == "X"]),
        sum(d$w[in_bin & d$arm == "Y"])
      )
      if (mode == "fill" && sum(counts) > 0) {
        counts <- counts / sum(counts)
      }
      bounds <- c(0, cumsum(counts))
      k <- match(z$fill[i], c("#112233", "#445566"))
      expect_equal(c(z$ymin[i], z$ymax[i]), bounds[c(k, k + 1)])
    }
  }
})

test_that("filled panels normalize even very small positive mass", {
  p <- histplot(
    x = c(.2, .3),
    hue = c("a", "b"),
    bins = c(0, 1),
    weights = c(1, 3) * 1e-12,
    multiple = "fill"
  )
  z <- ggplot2::get_layer_data(p, 1)
  expect_equal(z$ymax - z$ymin, c(.25, .75))
})
