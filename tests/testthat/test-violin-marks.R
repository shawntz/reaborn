# For each height the polygon has two vertices. Interpolating their smaller
# and larger coordinates recovers the drawn edges, including a split's flat side.
violin_layer <- function(b, geom) {
  hits <- vapply(b$plot$layers, function(l) inherits(l$geom, geom), logical(1))
  do.call(rbind, b$data[hits])
}

check_violin_marks <- function(
  d,
  inside,
  horizontal,
  grouped = FALSE,
  split = FALSE
) {
  cat <- if (horizontal) "y" else "x"
  val <- if (horizontal) "x" else "y"
  vars <- c("species", "bill_length_mm")
  if (horizontal) {
    vars <- rev(vars)
  }
  p <- violinplot(
    d,
    vars[1],
    vars[2],
    inner = inside,
    hue = if (grouped) "arm",
    split = split,
    cut = if (grouped) 0 else 2,
    gap = if (grouped) 0.15 else 0
  )
  b <- ggplot2::ggplot_build(p)
  poly <- violin_layer(b, "GeomPolygon")
  seg <- violin_layer(b, "GeomSegment")
  ends <- seg[[paste0(cat, "end")]]
  expect_true(all(ends > seg[[cat]]))
  expect_equal(seg[[val]], seg[[paste0(val, "end")]])
  groups <- levels(d$species)
  arms <- if (grouped) levels(d$arm) else "all"
  n <- if (inside == "quart") 3L * length(groups) * length(arms) else nrow(d)
  expect_equal(nrow(seg), n)

  mid <- (seg[[cat]] + ends) / 2
  for (i in seq_along(groups)) {
    for (j in seq_along(arms)) {
      rows <- d$species == groups[i]
      marks <- round(mid) == i
      outline <- round(poly[[cat]]) == i
      if (grouped) {
        rows <- rows & d$arm == arms[j]
        marks <- marks & (mid < i) == (j == 1)
        fill <- b$plot$scales$get_scales("fill")$map(arms[j])
        outline <- outline & poly$fill == fill
      }
      values <- d$bill_length_mm[rows]
      if (inside == "quart") {
        values <- quantile(values, c(.25, .5, .75), names = FALSE)
      }
      heights <- seg[[val]][marks]
      expect_equal(sort(heights), sort(values))
      edge <- function(side) {
        approx(
          poly[[val]][outline],
          poly[[cat]][outline],
          heights,
          ties = side
        )$y
      }
      expect_equal(seg[[cat]][marks], edge(min), tolerance = 1e-12)
      expect_equal(ends[marks], edge(max), tolerance = 1e-12)
    }
  }
}

test_that("quartiles and sticks cross each penguin violin at its local width", {
  d <- load_dataset("penguins")
  fields <- c("species", "island", "bill_length_mm", "bill_depth_mm")
  d <- d[complete.cases(d[fields]), ]
  d$species <- factor(d$species)
  expect_equal(nrow(d), 342L)
  for (horizontal in c(FALSE, TRUE)) {
    for (inside in c("quart", "stick")) {
      check_violin_marks(d, inside, horizontal)
    }
  }
})

test_that("dodged and split violins constrain marks to their own hue polygon", {
  d <- expand.grid(
    species = c("A", "B"),
    arm = c("first", "second"),
    k = seq_len(9)
  )
  d$bill_length_mm <- d$k^2 + 3 * as.integer(d$arm) + as.integer(d$species)
  for (horizontal in c(FALSE, TRUE)) {
    for (inside in c("quart", "stick")) {
      for (split in c(FALSE, TRUE)) {
        check_violin_marks(d, inside, horizontal, grouped = TRUE, split = split)
      }
    }
  }
})

test_that("box, point and empty violin interiors retain their geometry", {
  d <- data.frame(group = "one", value = c(1, 3, 6, 11, 12))
  build <- function(inner) {
    ggplot2::ggplot_build(violinplot(d, "group", "value", inner = inner))
  }
  box <- build("box")
  seg <- violin_layer(box, "GeomSegment")
  expect_equal(seg$x, seg$xend)
  expect_equal(sort(seg$y), c(1, 3))
  expect_equal(sort(seg$yend), c(11, 12))
  expect_equal(violin_layer(box, "GeomPoint")$y, 6)
  dots <- build("point")
  expect_equal(violin_layer(dots, "GeomPoint")$y, d$value)
  expect_null(violin_layer(dots, "GeomSegment"))
  bare <- build(NULL)
  expect_length(bare$data, 1)
  expect_equal(
    violin_layer(bare, "GeomPolygon"),
    violin_layer(box, "GeomPolygon")
  )
})

test_that("a group without variance cannot collapse a neighboring violin", {
  x <- rep(c("fixed", "varied"), each = 3)
  p <- violinplot(x = x, y = c(1, 1, 1, 2, 3, 4), inner = "stick")
  seg <- violin_layer(ggplot2::ggplot_build(p), "GeomSegment")
  expect_equal(seg$y, 2:4)
  expect_true(all(seg$x < seg$xend))
  expect_error(violinplot(x = x, y = rep(1, 6), inner = "quart"), "distinct")
})

test_that("facet names cannot replace violin segment endpoints", {
  d <- data.frame(group = "one", value = 1:8, end = rep(c(10, 20), each = 4))
  panels <- transform(d, end = factor(end), .rb_end = factor(end))
  for (horizontal in c(FALSE, TRUE)) {
    x <- if (horizontal) "value" else "group"
    y <- if (horizontal) "group" else "value"
    axis <- if (horizontal) "y" else "x"
    for (inside in c("box", "quart", "stick")) {
      plots <- list(
        violinplot(d, x, y, inner = inside) + ggplot2::facet_wrap(~end),
        catplot(panels, x, y, kind = "violin", inner = inside, col = "end"),
        catplot(panels, x, y, kind = "violin", inner = inside, col = ".rb_end")
      )
      for (p in plots) {
        b <- ggplot2::ggplot_build(p)
        seg <- violin_layer(b, "GeomSegment")
        n <- switch(inside, box = 2L, quart = 3L, stick = 4L)
        expect_equal(as.integer(table(seg$PANEL)), c(n, n))
        start <- seg[[axis]]
        finish <- seg[[paste0(axis, "end")]]
        if (inside == "box") {
          expect_equal(finish, rep(1, 2 * n))
        } else {
          expect_true(all(start < 1 & finish > 1))
          expect_equal(finish, 2 - start)
        }
      }
    }
  }
})
