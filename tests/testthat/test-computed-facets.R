cf_birds <- function() {
  raw <- load_dataset("penguins")
  fields <- c("species", "island", "bill_length_mm", "bill_depth_mm")
  birds <- raw[stats::complete.cases(raw[fields]), ]
  birds$species <- factor(birds$species)
  lower <- birds$bill_length_mm < stats::median(birds$bill_length_mm)
  birds$half <- factor(ifelse(lower, "Lower", "Upper"), c("Lower", "Upper"))
  birds$gentoo <- birds$species == "Gentoo"
  birds
}

cf_geom <- function(built, geom) {
  i <- which(vapply(
    built$plot$layers,
    function(layer) {
      inherits(layer$geom, geom)
    },
    logical(1)
  ))
  built$data[[i]]
}

# Recover the displayed facet and discrete x labels independently for each geom.
cf_layer <- function(built, geom, facets) {
  d <- cf_geom(built, geom)
  panels <- built$layout$layout
  labels <- panels[match(d$PANEL, panels$PANEL), facets, drop = FALSE]
  x <- built$layout$panel_scales_x[[1]]$get_labels()
  d$key <- do.call(paste, c(labels, list(x[as.integer(d$x)])))
  d[order(d$key), ]
}

test_that("inline and explicit facets estimate each penguin cell from its rows", {
  birds <- cf_birds()
  expect_equal(nrow(birds), 342)
  cells <- split(birds$bill_depth_mm, paste(birds$gentoo, birds$half))
  mu <- vapply(cells, mean, numeric(1))
  se <- vapply(cells, function(x) stats::sd(x) / sqrt(length(x)), numeric(1))
  facets <- list(
    ggplot2::facet_wrap(~ (species == "Gentoo")),
    ggplot2::facet_wrap(~gentoo)
  )
  plots <- list(
    GeomPoint = pointplot(birds, "half", "bill_depth_mm", errorbar = "se"),
    GeomCol = barplot(birds, "half", "bill_depth_mm", errorbar = "se")
  )
  for (geom in names(plots)) {
    for (facet in facets) {
      label <- names(facet$params$facets)
      b <- ggplot2::ggplot_build(plots[[geom]] + facet)
      marks <- cf_layer(b, geom, label)
      bars <- cf_layer(b, "GeomErrorbar", label)
      expect_equal(stats::setNames(marks$y, marks$key), mu)
      expect_equal(stats::setNames(bars$ymin, bars$key), mu - se)
      expect_equal(stats::setNames(bars$ymax, bars$key), mu + se)
    }
  }
})

test_that("countplot percentages use the combined panel denominator", {
  birds <- cf_birds()
  facet <- ggplot2::facet_wrap(~ (species == "Gentoo"))
  p <- countplot(birds, "half", stat = "percent") + facet
  b <- ggplot2::ggplot_build(p)
  bars <- cf_layer(b, "GeomBar", names(facet$params$facets))
  heights <- bars$ymax - bars$ymin
  expect_equal(as.numeric(tapply(heights, bars$PANEL, sum)), c(100, 100))
  counts <- with(birds, table(half, gentoo))
  pct <- 100 * proportions(counts, margin = 2)
  expect_equal(
    bars$key,
    c("FALSE Lower", "FALSE Upper", "TRUE Lower", "TRUE Upper")
  )
  expect_equal(heights, as.numeric(pct))
})

test_that("named facets retain their environment, order, options and additions", {
  d <- data.frame(
    cell = rep(c("B", "A"), each = 4),
    code = 1:4,
    estimate = 2^(1:8)
  )
  p <- pointplot(d, "cell", "estimate", errorbar = NULL)
  before <- p$data
  call <- attr(p, "reaborn_call")
  # The requested facet label also names the input and the plotted estimate.
  facet <- local({
    cutoff <- 2
    band <- function(x) {
      factor(ifelse(x > cutoff, "high", "low"), c("low", "high", "unused"))
    }
    ggplot2::facet_wrap(
      ggplot2::vars(estimate = band(.data$code)),
      ncol = 1,
      scales = "free_y",
      drop = FALSE,
      strip.position = "bottom",
      labeller = ggplot2::label_both
    )
  })
  q <- p +
    ggplot2::geom_hline(yintercept = 3) +
    ggplot2::scale_x_discrete(limits = c("A", "B")) +
    ggplot2::labs(title = "Cells") +
    facet
  b <- ggplot2::ggplot_build(q)
  panels <- b$layout$layout
  expect_equal(as.character(panels$estimate), c("low", "high", "unused"))
  expect_equal(panels$COL, rep(1, 3))
  expect_equal(panels$SCALE_Y, 1:3)
  expect_identical(q$facet$params$strip.position, "bottom")
  expect_identical(q$facet$params$labeller, ggplot2::label_both)
  expect_identical(q$labels$title, "Cells")
  expect_equal(b$layout$panel_scales_x[[1]]$get_labels(), c("A", "B"))
  expect_equal(cf_geom(b, "GeomHline")$yintercept, rep(3, 3))
  z <- cf_layer(b, "GeomPoint", "estimate")
  groups <- paste(ifelse(d$code > 2, "high", "low"), d$cell)
  expect_equal(
    stats::setNames(z$y, z$key),
    vapply(split(d$estimate, groups), mean, 0)
  )
  expect_identical(attr(q, "reaborn_call"), call)
  expect_identical(attr(p, "reaborn_call"), call)
  expect_identical(p$data, before)
  expect_s3_class(p$facet, "FacetNull")
})

test_that("mixed grid facets handle thresholds, pronouns and missing panels", {
  d <- data.frame(
    site = rep(c("S", "T"), each = 8),
    cell = rep(c("a", "b"), each = 4),
    code = c(1, 3, NA, 4),
    value = 1:16
  )
  field <- "code"
  cutoff <- 2
  d$high <- d$code > cutoff
  facets <- list(
    ggplot2::facet_grid(site ~ (code > cutoff)),
    ggplot2::facet_grid(
      rows = ggplot2::vars(.data$site),
      cols = ggplot2::vars(high = .data[[field]] > .env$cutoff)
    ),
    ggplot2::facet_grid(site ~ high)
  )
  groups <- paste(d$site, d$high, d$cell)
  cells <- split(d$value, groups)
  p <- barplot(d, "cell", "value", errorbar = NULL)
  for (facet in facets) {
    labels <- c("site", names(facet$params$cols))
    bars <- cf_layer(ggplot2::ggplot_build(p + facet), "GeomCol", labels)
    expect_equal(stats::setNames(bars$y, bars$key), vapply(cells, mean, 0))
  }
  count <- countplot(d, "cell", stat = "proportion") + facets[[2]]
  bars <- cf_layer(ggplot2::ggplot_build(count), "GeomBar", c("site", "high"))
  expect_equal(bars$key, names(cells))
  expect_equal(
    as.numeric(tapply(bars$ymax - bars$ymin, bars$PANEL, sum)),
    rep(1, 6)
  )
  dots <- stripplot(d, "cell", "value", jitter = FALSE)
  z <- cf_layer(
    ggplot2::ggplot_build(dots + facets[[2]]),
    "GeomPoint",
    c("site", "high")
  )
  expect_equal(z$key[order(z$y)], groups)
})

test_that("unevaluable computed facets give a clear diagnostic", {
  p <- pointplot(cf_birds(), "half", "bill_depth_mm", errorbar = NULL)
  expect_error(p + ggplot2::facet_wrap(~ (absent_field > 0)), "[Ff]acet")
  expect_error(p + ggplot2::facet_wrap(~ head(species, 2)), "[Ff]acet")
})

test_that("weighted estimates and CIs pool original rows within panel, hue and category", {
  cells <- expand.grid(
    source = c("a", "b", "c"),
    cell = c("second", "first"),
    arm = c("control", "treated"),
    stringsAsFactors = FALSE
  )
  d <- cells[rep(1:12, c(2, 6, 4, 5, 3, 7, 3, 8, 5, 7, 2, 6)), ]
  i <- seq_len(nrow(d))
  d$value <- (i * 13) %% 47
  d$w <- (i * 7) %% 11 + 1
  d$.rb_facet_1 <- i
  d$w[7] <- d$value[12] <- NA_real_
  clean <- d[complete.cases(d), ]
  groups <- with(clean, paste(source != "c", cell, arm))
  expected <- vapply(
    split(clean, groups),
    function(g) {
      set.seed(19)
      means <- replicate(109, {
        idx <- sample.int(nrow(g), replace = TRUE)
        weighted.mean(g$value[idx], g$w[idx])
      })
      c(weighted.mean(g$value, g$w), quantile(means, c(.1, .9), names = FALSE))
    },
    numeric(3)
  )

  p <- pointplot(
    d,
    "cell",
    "value",
    hue = "arm",
    weights = d$w,
    hue_order = c("treated", "control"),
    errorbar = list("ci", 80),
    seed = 19,
    n_boot = 109
  ) +
    ggplot2::facet_wrap(ggplot2::vars(pooled = source != "c"))
  b <- ggplot2::ggplot_build(p)
  arm <- c("control", "treated")
  colors <- b$plot$scales$get_scales("colour")$map(arm)
  for (geom in c("GeomPoint", "GeomErrorbar")) {
    marks <- cf_layer(b, geom, "pooled")
    key <- paste(marks$key, arm[match(marks$colour, colors)])
    expect_equal(sort(key), colnames(expected))
    if (geom == "GeomPoint") {
      expect_equal(marks$y, unname(expected[1, key]))
    } else {
      expect_equal(marks$ymin, unname(expected[2, key]))
      expect_equal(marks$ymax, unname(expected[3, key]))
    }
  }
  expect_identical(d$.rb_facet_1, i)
})

test_that("layers with their own observations use the computed facet", {
  d <- data.frame(x = "a", y = 1:6, code = 1:6)
  f <- ggplot2::facet_wrap(ggplot2::vars(large = code > 3))
  expr <- f$params$facets
  p <- pointplot(d, "x", "y", errorbar = NULL) +
    ggplot2::geom_hline(data = d[6, ], ggplot2::aes(yintercept = y)) +
    f
  b <- ggplot2::ggplot_build(p)
  line <- cf_geom(b, "GeomHline")
  expect_equal(line$yintercept, 6)
  expect_equal(line$PANEL, b$layout$layout$PANEL[b$layout$layout$large])
  expect_identical(f$params$facets, expr)
})

test_that("grid margins pool observations and normalize their own counts", {
  d <- data.frame(x = "one", y = 1:8, code = c(1:3, 1:4, 4), site = rep(1:2, 4))
  f <- ggplot2::facet_grid(
    rows = ggplot2::vars(site),
    cols = ggplot2::vars(third = code == 3),
    margins = TRUE
  )
  p <- pointplot(d, "x", d$y, weights = 8:1, errorbar = NULL) + f
  b <- ggplot2::ggplot_build(p)
  z <- cf_geom(b, "GeomPoint")
  panels <- b$layout$layout
  expect_equal(nrow(z), 9L)
  for (j in seq_len(nrow(panels))) {
    site <- as.character(panels$site[j])
    third <- as.character(panels$third[j])
    rows <- (site == "(all)" | site == d$site) &
      (third == "(all)" | third == (d$code == 3))
    expect_equal(
      z$y[z$PANEL == panels$PANEL[j]],
      weighted.mean(d$y[rows], (8:1)[rows])
    )
  }
  # An additional layer can introduce a site absent from the summary rows.
  extra <- ggplot2::geom_hline(
    data = data.frame(site = 3L, code = 3L, reference = 7),
    ggplot2::aes(yintercept = reference)
  )
  b <- ggplot2::ggplot_build(
    pointplot(d, "x", "y", errorbar = NULL) + extra + f
  )
  lines <- cf_geom(b, "GeomHline")
  panels <- b$layout$layout
  expect_setequal(
    lines$PANEL,
    panels$PANEL[
      panels$site %in% c("3", "(all)") & panels$third %in% c("TRUE", "(all)")
    ]
  )
  bars <- countplot(d, "code", stat = "percent") + f
  z <- cf_geom(ggplot2::ggplot_build(bars), "GeomBar")
  expect_equal(as.numeric(tapply(z$ymax - z$ymin, z$PANEL, sum)), rep(100, 9))
})

test_that("percentages share a panel denominator across hue and category", {
  d <- cf_birds()
  p <- countplot(d, "half", hue = "island", stat = "percent") +
    ggplot2::facet_wrap(ggplot2::vars(group = species == "Gentoo"))
  b <- ggplot2::ggplot_build(p)
  bars <- cf_geom(b, "GeomBar")
  layout <- b$layout$layout
  group <- layout$group[match(bars$PANEL, layout$PANEL)]
  half <- b$layout$panel_scales_x[[1]]$get_labels()[round(bars$x)]
  islands <- unique(as.character(d$island))
  fills <- b$plot$scales$get_scales("fill")$map(islands)
  island <- islands[match(bars$fill, fills)]
  counts <- with(d, table(half, island, gentoo))
  pct <- 100 * proportions(counts, margin = 3)
  key <- cbind(half, island, as.character(group))
  expect_equal(nrow(bars), length(pct))
  expect_equal(bars$ymax - bars$ymin, as.numeric(pct[key]))
})
