# Figure-level interface for categorical plots

Port of `seaborn.catplot`. Dispatches to
[stripplot](https://reaborn.org/dev/reference/stripplot.md)
(`kind = "strip"`),
[boxplot](https://reaborn.org/dev/reference/boxplot.md),
[barplot](https://reaborn.org/dev/reference/barplot.md),
[pointplot](https://reaborn.org/dev/reference/pointplot.md), or
[countplot](https://reaborn.org/dev/reference/countplot.md) and adds
row/col faceting. Returns a faceted
[reaborn_plot](https://reaborn.org/dev/reference/reaborn_plot.md).

## Usage

``` r
catplot(
  data = NULL,
  x = NULL,
  y = NULL,
  hue = NULL,
  row = NULL,
  col = NULL,
  kind = "strip",
  estimator = "mean",
  errorbar = list("ci", 95),
  n_boot = 1000,
  seed = NULL,
  units = NULL,
  weights = NULL,
  order = NULL,
  hue_order = NULL,
  row_order = NULL,
  col_order = NULL,
  col_wrap = NULL,
  height = 5,
  aspect = 1,
  orient = NULL,
  color = NULL,
  palette = NULL,
  legend = "auto",
  facet_kws = NULL,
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

- row, col, col_wrap, row_order, col_order:

  Faceting controls.

- kind:

  One of `"strip"`, `"box"`, `"bar"`, `"point"`, `"count"`.

- estimator, errorbar, n_boot, seed:

  Aggregation settings (bar/point).

- units:

  Reserved. Leave as `NULL` with weights.

- weights:

  A numeric column name or vector for `kind = "bar"` or `"point"`.
  Vectors must match the rows before missing facets are removed.

- order, hue_order:

  Level orderings.

- height, aspect:

  Facet sizing (stored as attributes).

- orient:

  `"v"`, `"h"`, or `NULL` to infer.

- color:

  Single color override.

- palette:

  Palette for the hue mapping.

- legend:

  Legend control.

- facet_kws:

  Reserved for compatibility.

- ...:

  Passed to the underlying plotter.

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
tips <- load_dataset("tips")
catplot(data = tips, x = "day", y = "total_bill", hue = "smoker",
        kind = "box", col = "time")


catplot(data = tips, x = "day", y = "total_bill", kind = "bar", col = "time")
```
