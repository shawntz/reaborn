# Figure-level interface for relational plots

Port of `seaborn.relplot`. Draws
[scatterplot](https://reaborn.org/dev/reference/scatterplot.md)
(`kind = "scatter"`) or
[lineplot](https://reaborn.org/dev/reference/lineplot.md)
(`kind = "line"`) onto a grid of facets defined by `row`/`col`. Returns
a [reaborn_plot](https://reaborn.org/dev/reference/reaborn_plot.md) (a
faceted ggplot) with the legend outside, like a seaborn FacetGrid.

## Usage

``` r
relplot(
  data = NULL,
  x = NULL,
  y = NULL,
  hue = NULL,
  size = NULL,
  style = NULL,
  units = NULL,
  weights = NULL,
  row = NULL,
  col = NULL,
  col_wrap = NULL,
  row_order = NULL,
  col_order = NULL,
  palette = NULL,
  hue_order = NULL,
  hue_norm = NULL,
  sizes = NULL,
  size_order = NULL,
  size_norm = NULL,
  markers = NULL,
  dashes = NULL,
  style_order = NULL,
  legend = "auto",
  kind = "scatter",
  height = 5,
  aspect = 1,
  facet_kws = NULL,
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

  A numeric column name or vector for `kind = "line"`. Vectors must
  match the rows before missing facets are removed.

- row, col:

  Column names to facet by.

- col_wrap:

  Wrap the column facets at this width.

- row_order, col_order:

  Facet orderings.

- palette, hue_order, hue_norm:

  Control the color mapping.

- sizes, size_order, size_norm:

  Control the size mapping.

- dashes, markers:

  Style mapping controls.

- style_order:

  Order of style levels.

- legend:

  `"auto"`, `"brief"`, `"full"`, or `FALSE`.

- kind:

  `"scatter"` or `"line"`.

- height, aspect:

  Facet height (inches) and aspect ratio (stored as attributes used as
  defaults when saving).

- facet_kws:

  Reserved for compatibility.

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
relplot(
  data = fmri, x = "timepoint", y = "signal",
  hue = "event", col = "region", kind = "line"
)


tips <- load_dataset("tips")
relplot(data = tips, x = "total_bill", y = "tip", hue = "day", col = "time")
```
