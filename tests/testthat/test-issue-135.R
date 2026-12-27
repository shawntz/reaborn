test_that("facet orders select observations before computing panel statistics", {
  d <- data.frame(
    t = rep(1:3, 3),
    score = 1:9,
    site = rep(LETTERS[1:3], each = 3)
  )
  p <- catplot(
    d,
    "t",
    kind = "count",
    stat = "percent",
    col = "site",
    col_order = "A"
  )
  b <- ggplot2::ggplot_build(p)
  expect_equal(as.character(b$layout$layout$site), "A")
  z <- b$data[[1]]
  expect_equal(z$ymax - z$ymin, rep(100 / 3, 3))

  q <- relplot(
    d,
    "t",
    "score",
    kind = "line",
    col = "site",
    col_order = c("C", "A"),
    col_wrap = 1,
    errorbar = NULL
  )
  b <- ggplot2::ggplot_build(q)
  expect_equal(as.character(b$layout$layout$site), c("C", "A"))
  expect_equal(b$layout$layout$ROW, 1:2)
  z <- b$data[[1]]
  expect_equal(z$y[order(z$PANEL, z$x)], c(7:9, 1:3))

  # Excluded panels must not contribute to shared histogram normalization.
  h <- displot(
    d,
    d$t,
    weights = d$score,
    row = "site",
    row_order = "B",
    bins = 1:4,
    stat = "probability",
    common_norm = TRUE
  )
  bars <- ggplot2::get_layer_data(h, 1)
  expect_equal(bars$ymax - bars$ymin, (4:6) / 15)
  expect_error(
    relplot(d, "t", "score", col = "site", col_order = "Z"),
    "No observations"
  )
  expect_error(catplot(d, "t", kind = "count", row = "stie"), "row")
})

test_that("crossed facet selections filter values and weights in lockstep", {
  d <- expand.grid(site = letters[1:3], day = 1:3, trial = 1:2)
  d$value <- seq_len(nrow(d))^2
  d$w <- seq_len(nrow(d))
  d$w[d$site == "b" | d$day == 2] <- 0
  d$cell <- "one"
  p <- catplot(
    d,
    "cell",
    d$value,
    weights = d$w,
    kind = "point",
    row = "day",
    row_order = c(3, 1),
    col = "site",
    col_order = c("c", "a"),
    errorbar = NULL
  )
  b <- ggplot2::ggplot_build(p)
  panels <- b$layout$layout
  expect_equal(as.character(panels$site), c("c", "a", "c", "a"))
  expect_equal(as.character(panels$day), c("3", "3", "1", "1"))
  points <- b$data[[3]]
  for (i in seq_len(nrow(panels))) {
    rows <- as.character(d$site) == as.character(panels$site[i]) &
      d$day == as.character(panels$day[i])
    expect_equal(
      points$y[points$PANEL == panels$PANEL[i]],
      weighted.mean(d$value[rows], d$w[rows])
    )
  }
  expect_error(
    catplot(
      d,
      "cell",
      "value",
      weights = d$w[1:6],
      kind = "bar",
      col = "site",
      col_order = "c"
    ),
    "length"
  )
})

test_that("unit vectors follow both facet selection and missing rows", {
  d <- data.frame(
    t = rep(1:3, 6),
    score = 1:18,
    site = rep(c(NA, "B", "C"), each = 6),
    id = rep(letters[1:6], each = 3)
  )
  for (sites in list("C", c("C", "B"))) {
    lines <- function(units) {
      p <- relplot(
        d,
        "t",
        "score",
        kind = "line",
        col = "site",
        col_order = sites,
        units = units,
        estimator = NULL
      )
      z <- ggplot2::get_layer_data(p, 1)
      z[order(z$PANEL, z$group, z$x), c("PANEL", "group", "x", "y")]
    }
    z <- lines(d$id)
    expect_equal(z, lines("id"))
    expect_equal(z$y, if (length(sites) == 1) 13:18 else c(13:18, 7:12))
    expect_equal(as.integer(table(z$group)), rep(3L, 2L * length(sites)))
    expect_error(lines(d$id[-1]), "length")
  }
})

test_that("all custom distribution layers use the requested facet order", {
  d <- data.frame(g = "A", value = 1:6, site = rep(c("two", "one"), each = 3))
  for (horizontal in c(FALSE, TRUE)) {
    axes <- if (horizontal) c("value", "g") else c("g", "value")
    for (inner in c("box", "quart", "stick", "point")) {
      p <- catplot(
        d,
        axes[1],
        axes[2],
        kind = "violin",
        inner = inner,
        col = "site",
        col_order = c("two", "one")
      )
      b <- ggplot2::ggplot_build(p)
      expect_equal(as.character(b$layout$layout$site), c("two", "one"))
      for (z in b$data[-1]) {
        v <- if (horizontal) z$x else z$y
        expect_equal(as.integer(z$PANEL), ifelse(v <= 3, 1L, 2L))
      }
    }
    q <- catplot(d, axes[1], axes[2], kind = "boxen", row = "site")
    b <- ggplot2::ggplot_build(q)
    expect_equal(as.character(b$layout$layout$site), c("two", "one"))
    z <- b$data[[2]]
    v <- if (horizontal) z$x else z$y
    expect_equal(v[order(z$PANEL)], c(2, 5))
  }
})
