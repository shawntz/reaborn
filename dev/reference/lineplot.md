# Draw a line plot with aggregation and error bands

Port of `seaborn.lineplot`. When the data has repeated observations per
x value, they are aggregated (default: mean) and an error band (default:
95% bootstrap CI) is drawn. Returns a
[reaborn_plot](https://reaborn.org/dev/reference/reaborn_plot.md).

## Usage

``` r
lineplot(
  data = NULL,
  x = NULL,
  y = NULL,
  hue = NULL,
  size = NULL,
  style = NULL,
  units = NULL,
  weights = NULL,
  palette = NULL,
  hue_order = NULL,
  hue_norm = NULL,
  sizes = NULL,
  size_order = NULL,
  size_norm = NULL,
  dashes = TRUE,
  markers = NULL,
  style_order = NULL,
  estimator = "mean",
  errorbar = list("ci", 95),
  n_boot = 1000,
  seed = NULL,
  orient = "x",
  sort = TRUE,
  err_style = "band",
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

  Column names (strings) or vectors giving the axes.

- hue, size, style:

  Column names/vectors for color, size, and marker-style semantics.

- units:

  A column name or vector identifying separate lines. This bypasses
  aggregation and cannot be combined with weights.

- weights:

  A numeric column name or a numeric vector with one weight per original
  observation. See Observation weights below.

- palette, hue_order, hue_norm:

  Control the color mapping.

- sizes, size_order, size_norm:

  Control the size mapping.

- dashes, markers:

  Style mapping controls.

- style_order:

  Order of style levels.

- estimator:

  Aggregation function name or callable (default `"mean"`; `NULL` to
  plot all observations).

- errorbar:

  Error representation: a method name or `list(method, level)` (default
  `list("ci", 95)`).

- n_boot, seed:

  Bootstrap settings for `errorbar = "ci"`.

- orient:

  With weights, `"x"` estimates y at each x and `"y"` estimates x at
  each y. Unweighted calls group by x.

- sort, err_style, err_kws:

  Sorting, interval style and style options.

- legend:

  `"auto"`, `"brief"`, `"full"`, or `FALSE`.

- .facet_vars:

  Internal; facet columns forwarded by the figure-level dispatchers
  (catplot/displot/relplot). Not intended for direct use.

- ...:

  Passed to
  [ggplot2::geom_line](https://ggplot2.tidyverse.org/reference/geom_path.html).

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

## Examples

``` r
fmri <- load_dataset("fmri")
# Aggregated mean with a 95% bootstrap CI band across repeated observations
lineplot(data = fmri, x = "timepoint", y = "signal", hue = "event")

tips <- load_dataset("tips")
lineplot(tips, "size", "tip", weights = tips$total_bill,
         errorbar = list("ci", 90), n_boot = 200, seed = 42)

# Add a style semantic to distinguish brain regions
lineplot(
  data = fmri, x = "timepoint", y = "signal",
  hue = "event", style = "region"
)
```
