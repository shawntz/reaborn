# Show point estimates and errors with markers

Port of `seaborn.pointplot`. Returns a
[reaborn_plot](https://reaborn.org/dev/reference/reaborn_plot.md).

## Usage

``` r
pointplot(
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
  color = NULL,
  palette = NULL,
  markers = "o",
  linestyles = "-",
  dodge = FALSE,
  orient = NULL,
  capsize = 0,
  legend = "auto",
  err_kws = NULL,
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

- color:

  Single color override.

- palette:

  Palette for the hue mapping.

- markers, linestyles:

  Marker and line styling.

- dodge:

  Dodge points by hue.

- orient:

  `"v"`, `"h"`, or `NULL` to infer.

- capsize:

  Width of the error bar caps.

- legend:

  Legend control.

- err_kws:

  Passed to the error bar geom.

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
tips <- load_dataset("tips")
pointplot(data = tips, x = "time", y = "total_bill", hue = "smoker")


# Compute the panel on the original rows and estimate within each panel
pointplot(tips, "day", "tip", weights = "size", seed = 42) +
  ggplot2::facet_wrap(ggplot2::vars(large = size >= 3))
#> `geom_line()`: Each group consists of only one observation.
#> ℹ Do you need to adjust the group aesthetic?
#> `geom_line()`: Each group consists of only one observation.
#> ℹ Do you need to adjust the group aesthetic?


# Dodge the hue levels and add caps to the error bars
pointplot(
  data = tips, x = "day", y = "total_bill", hue = "sex",
  dodge = TRUE, capsize = 0.1
)
```
