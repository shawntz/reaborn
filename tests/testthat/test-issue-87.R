test_that("clustering permutes cell labels, masks and coordinates together", {
  skip_if_not_installed("patchwork")
  skip_if_not_installed("ggdendro")
  m <- rbind(A = c(1, 3, 2), B = c(2, 4, 3), C = c(10, 16, 11))
  colnames(m) <- c("x", "y", "z")
  labels <- outer(rownames(m), colnames(m), paste)
  mask <- m == 1 | m == 11

  for (rows in c(FALSE, TRUE)) {
    for (cols in c(FALSE, TRUE)) {
      i <- if (rows) hclust(dist(m), "average")$order else 1:3
      j <- if (cols) hclust(dist(t(m)), "average")$order else 1:3
      p <- clustermap(
        m,
        row_cluster = rows,
        col_cluster = cols,
        annot = labels,
        mask = mask
      )[[4]]
      expected <- m
      expected[mask] <- NA
      expect_equal(p$data$value, as.vector(expected[i, j]))
      expect_equal(levels(p$data$row), rev(rownames(m)[i]))
      expect_equal(levels(p$data$col), colnames(m)[j])

      text <- ggplot2::get_layer_data(p, 2)
      at <- cbind(i[4 - as.integer(text$y)], j[as.integer(text$x)])
      expect_equal(nrow(text), sum(!mask))
      expect_false(any(mask[at]))
      expect_equal(text$label, labels[at])

      plain <- clustermap(unname(m), row_cluster = rows, col_cluster = cols)[[
        4
      ]]
      expect_equal(levels(plain$data$row), as.character(rev(i)))
      expect_equal(levels(plain$data$col), as.character(j))
      expect_equal(plain$data$value, as.vector(m[i, j]))
    }
  }
})

test_that("clustered annotations distinguish flags from cell data", {
  skip_if_not_installed("patchwork")
  skip_if_not_installed("ggdendro")
  m <- matrix(c(1, 3, 11, 4, 2, 15), nrow = 3)
  p <- clustermap(m, annot = TRUE, fmt = "d")[[4]]
  expect_equal(as.numeric(ggplot2::get_layer_data(p, 2)$label), p$data$value)
  p <- clustermap(m, annot = m > 4)[[4]]
  expect_equal(ggplot2::get_layer_data(p, 2)$label, p$data$value > 4)
  expect_error(clustermap(m, mask = t(m > 4)), "mask")
  expect_error(clustermap(m, annot = t(m)), "annot")
})
