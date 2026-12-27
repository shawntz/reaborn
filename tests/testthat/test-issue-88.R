test_that("row dendrogram branches and heatmap labels share an order", {
  skip_if_not_installed("patchwork")
  skip_if_not_installed("ggdendro")
  m <- rbind(A = c(1, 3, 2), B = c(2, 4, 3), C = c(10, 16, 11))
  hc <- hclust(dist(m), method = "average")
  expect_equal(hc$order, c(3, 1, 2))
  for (cols in c(FALSE, TRUE)) {
    plots <- clustermap(m, col_cluster = cols)
    tree <- ggplot2::ggplot_build(plots[[3]])
    heat <- ggplot2::ggplot_build(plots[[4]])
    labels <- heat$layout$panel_scales_y[[1]]$get_labels()
    expect_equal(labels, rev(rownames(m)[hc$order]))
    expect_equal(
      tree$layout$panel_params[[1]]$y.range,
      heat$layout$panel_params[[1]]$y.range
    )

    z <- tree$data[[1]]
    leaves <- z[z$xend == 0, ]
    expect_equal(sort(leaves$yend), 1:3)
    heights <- stats::setNames(abs(leaves$x), labels[leaves$yend])
    expect_equal(
      heights[c("A", "B", "C")],
      c(A = sqrt(3), B = sqrt(3), C = hc$height[2])
    )
    # The internal edge joins the midpoint of A and B to the root branch.
    internal <- z[z$xend != 0 & z$x != z$xend, ]
    expect_equal(internal$y, 1.5)
    expect_equal(internal$yend, 1.5)
    expect_equal(abs(c(internal$xend, internal$x)), hc$height)
  }
})
