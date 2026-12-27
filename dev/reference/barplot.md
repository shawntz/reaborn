# Show point estimates and errors as bars

Port of `seaborn.barplot`. Bar heights are an aggregate (default mean)
with a bootstrap CI error bar. Returns a
[reaborn_plot](https://reaborn.org/dev/reference/reaborn_plot.md).

## Usage

``` r
barplot(
  data = NULL,
  x = NULL,
  y = NULL,
  hue = NULL,
  order = NULL,
  hue_order = NULL,
  estimator = "mean",
  errorbar = list("ci", 95),
  n_boot = 1000,
  seed = NULL,
  units = NULL,
  weights = NULL,
  orient = NULL,
  color = NULL,
  palette = NULL,
  saturation = 0.75,
  fill = TRUE,
  width = 0.8,
  dodge = "auto",
  gap = 0,
  capsize = 0,
  err_kws = NULL,
  legend = "auto",
  .facet_vars = NULL,
  ...
)
```

## Arguments

- data:

  A data frame.

- x, y:

  Variables; the categorical one defines the groups.

- hue:

  Grouping variable for color (dodged).

- order, hue_order:

  Level orderings.

- estimator:

  Estimator name or function. Weights require `"mean"`.

- errorbar:

  Interval method or `list(method, level)`. Use `NULL` for estimates
  alone. The default is a 95 percent bootstrap interval.

- n_boot, seed:

  Number of bootstrap draws and optional random seed.

- units:

  Reserved. Leave as `NULL` with weights.

- weights:

  A numeric column name or a numeric vector with one weight per original
  observation. See Observation weights below.

- orient:

  `"v"`, `"h"`, or `NULL` to infer.

- color, palette, saturation, fill:

  Color controls (saturation default 0.75).

- width, gap:

  Box width and gap between dodged boxes.

- dodge:

  How to dodge bars by hue (`"auto"`, `TRUE`, or `FALSE`).

- capsize:

  Width of the error bar caps.

- err_kws:

  Passed to the error bar geom.

- legend:

  Legend control.

- .facet_vars:

  Internal; facet columns forwarded by the figure-level dispatchers
  (catplot/displot/relplot). Not intended for direct use.

- ...:

  Passed to the bar geom.

## Value

A `reaborn_plot`.

## Observation weights

Use `estimator = "mean"`, `units = NULL` and `errorbar = NULL`, `"ci"`
or `list("ci", level)` with a percentage from 0 to 100. Weights must be
finite and nonnegative. Rows missing either value or weight are omitted
together. A group with no complete pairs has no estimate. If all groups
are omitted, the plot is empty. A remaining group with zero total weight
raises an error. A singleton has no interval.

For each group, draw rows uniformly with replacement and recompute
[`stats::weighted.mean()`](https://rdrr.io/r/stats/weighted.mean.html)
on the paired values and weights. Zero-weight rows participate in
sampling. Percentiles exclude draws with zero total weight. If none
remain there is no interval. A fixed `seed` repeats the draws in R.
Python uses a different random number generator.

## Computed facets

Adding
[`ggplot2::facet_wrap()`](https://ggplot2.tidyverse.org/reference/facet_wrap.html)
or
[`ggplot2::facet_grid()`](https://ggplot2.tidyverse.org/reference/facet_grid.html)
evaluates the formula or
[`ggplot2::vars()`](https://ggplot2.tidyverse.org/reference/vars.html)
expressions on the original data frame before grouping by panel,
category and hue. Each expression must return one atomic value per
observation. Missing facet values form a panel, as with an explicit
column. Figure-level `row` and `col` instead omit those rows.

## Examples

``` r
penguins <- load_dataset("penguins")
barplot(data = penguins, x = "island", y = "body_mass_g")

barplot(data = penguins, x = "island", y = "body_mass_g", hue = "sex")

d <- data.frame(cell = "A", value = c(0, 10), w = c(1, 9))
barplot(d, "cell", "value", weights = "w", errorbar = NULL)
```
