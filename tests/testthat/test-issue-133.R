test_that("unknown column names cannot silently pool groups", {
  d <- data.frame(
    time = rep(1:3, 2),
    score = c(1, 5, 2, 11, 15, 12),
    arm = rep(c("placebo", "active"), each = 3)
  )
  p <- lineplot(d, "time", "score", hue = "arm", errorbar = NULL)
  z <- ggplot2::get_layer_data(p, 1)
  expect_equal(unname(split(z$y, z$group)), list(c(1, 5, 2), c(11, 15, 12)))
  expect_error(pointplot(d, "armm", "score", errorbar = NULL), "armm")
  expect_error(scatterplot(d, "time", "scroe"), "scroe")
  expect_error(lineplot(d, "time", "score", hue = "amr"), "amr")
  expect_error(relplot(d, "time", "score", col = "arm", style = "amr"), "amr")
  expect_error(catplot(d, "time", "score", hue = "amr"), "amr")
  expect_error(displot(d, "scroe"), "scroe")
})

test_that("non-scalar assignments must match the original observation count", {
  d <- data.frame(
    t = rep(1:3, 2),
    score = 1:6,
    site = c(rep("A", 3), rep(NA, 3))
  )
  for (role in c("x", "y", "size", "style", "hue", "units")) {
    args <- list(data = d, x = "t", y = "score", errorbar = NULL)
    args[[role]] <- 1:2
    expect_error(do.call(lineplot, args), paste0(role, ".*length"))
  }
  expect_error(lineplot(x = 1:6, y = 1:3), "y.*length")
  expect_error(pointplot(d, x = 1:2, y = 3:4), "x.*length")
  expect_error(pointplot(d, x = "t", y = numeric()), "y.*length")
  expect_error(relplot(d, "t", "score", col = "site", hue = 1:3), "length")
  expect_error(catplot(d, 1:3, "score", row = "site"), "length")
})

test_that("intentional constants and character vectors remain unambiguous", {
  d <- data.frame(t = 1:3, value = 4:6, site = c(NA, "A", NA))
  p <- pointplot(d, I("t"), "value", errorbar = NULL)
  expect_equal(as.character(p$data$.cat), "t")
  expect_equal(p$data$estimate, 5)
  p <- scatterplot(d, I("t"), 3)
  z <- ggplot2::get_layer_data(p, 1)
  expect_equal(as.numeric(z$x), rep(1, 3))
  expect_equal(z$y, rep(3, 3))
  expect_equal(countplot(d, x = factor("all"))$data$value, 3)
  expect_equal(
    pointplot(x = I("all"), y = 1:3, errorbar = NULL)$data$estimate,
    2
  )
  # A vector reduced to one row by the facet mask is still a literal vector.
  for (one in c("label", "t")) {
    p <- catplot(d, c("a", one, "b"), "value", col = "site", kind = "point")
    expect_equal(as.character(p$data$.cat), one)
    expect_equal(p$data$estimate, 5)
  }
})
