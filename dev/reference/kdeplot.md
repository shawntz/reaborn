# Plot a univariate or bivariate kernel density estimate

Estimate a distribution with Gaussian kernels. Returns a
[reaborn_plot](https://reaborn.org/dev/reference/reaborn_plot.md).

## Usage

``` r
kdeplot(
  data = NULL,
  x = NULL,
  y = NULL,
  hue = NULL,
  weights = NULL,
  palette = NULL,
  hue_order = NULL,
  hue_norm = NULL,
  color = NULL,
  fill = NULL,
  multiple = "layer",
  common_norm = TRUE,
  common_grid = FALSE,
  cumulative = FALSE,
  bw_method = "scott",
  bw_adjust = 1,
  log_scale = NULL,
  levels = 10,
  thresh = 0.05,
  gridsize = 200,
  cut = 3,
  clip = NULL,
  legend = TRUE,
  .facet_vars = NULL,
  ...
)
```

## Arguments

- data:

  A data frame.

- x, y:

  Column name/vector for the histogram variable (use `y` for a
  horizontal histogram).

- hue:

  Grouping variable for color.

- weights:

  A column name or numeric vector with one weight per original
  observation. Weights must be finite and nonnegative. Missing
  observations and weights are omitted together. Each group needs
  positive total weight and positive variance in every direction.
  Weighted estimates require `multiple = "layer"`. Weighted bivariate
  estimates do not support `cumulative = TRUE`, clipping, or facets.

- palette, hue_order, hue_norm, color:

  Color controls.

- fill:

  Fill under the density curve (default `FALSE`).

- multiple:

  `"layer"`, `"stack"`, or `"fill"`.

- common_norm, common_grid:

  Share normalization / evaluation grid across hue groups.

- cumulative:

  Plot the cumulative distribution.

- bw_method, bw_adjust:

  Bandwidth controls (scipy-compatible).

- log_scale:

  Reserved for compatibility.

- levels, thresh:

  Bivariate contour levels and density threshold. Manual ggplot2 facets
  are supported for univariate curves. Adding facets to bivariate
  contours raises an error because the contour breaks depend on the
  fitted surface.

- gridsize, cut, clip:

  KDE grid controls.

- legend:

  Show the legend.

- .facet_vars:

  Internal; facet columns forwarded by the figure-level dispatchers
  (catplot/displot/relplot). Not intended for direct use.

- ...:

  Passed to the bar geom.

## Value

A `reaborn_plot`.

## Details

Weighted estimates use the weighted sample covariance and effective
sample size to select the bandwidth. With `common_norm = TRUE`, each
group's share of the total weight scales its density or cumulative
curve. With `common_norm = FALSE`, each group is normalized
independently.

## Examples

``` r
penguins <- load_dataset("penguins")
kdeplot(x = c(0, 2, 6), weights = c(8, 1, 1))

kdeplot(data = penguins, x = "flipper_length_mm", hue = "species", fill = TRUE)

kdeplot(data = penguins, x = "flipper_length_mm", hue = "species", multiple = "stack")
```
