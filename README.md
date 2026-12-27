# reaborn <img src="man/figures/logo.png" align="right" height="139" alt="reaborn logo" />

<!-- badges: start -->

[![dev version](https://raw.githubusercontent.com/shawntz/reaborn/refs/heads/badges/main-branch-version.svg)](https://github.com/shawntz/reaborn/tree/main)
[![CRAN
status](https://www.r-pkg.org/badges/version/reaborn)](https://CRAN.R-project.org/package=reaborn)
[![downloads](http://cranlogs.r-pkg.org/badges/grand-total/reaborn?color=brightgreen)](https://cran.r-project.org/package=badger)
[![Lifecycle: experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![build](https://github.com/shawntz/reaborn/actions/workflows/build.yml/badge.svg)](https://github.com/shawntz/reaborn/actions/workflows/build.yml)
[![air format check](https://github.com/shawntz/reaborn/actions/workflows/air-format-check.yml/badge.svg)](https://github.com/shawntz/reaborn/actions/workflows/air-format-check.yml)
[![air format suggest](https://github.com/shawntz/reaborn/actions/workflows/air-format-suggest.yaml/badge.svg)](https://github.com/shawntz/reaborn/actions/workflows/air-format-suggest.yaml)
[![spellcheck](https://github.com/shawntz/reaborn/actions/workflows/spellcheck.yml/badge.svg)](https://github.com/shawntz/reaborn/actions/workflows/spellcheck.yml)
[![website](https://github.com/shawntz/reaborn/actions/workflows/pkgdown.yaml/badge.svg)](https://github.com/shawntz/reaborn/actions/workflows/pkgdown.yaml)

<!-- badges: end -->

**reaborn** brings familiar [seaborn](https://seaborn.pydata.org/) plotting
functions, palettes and themes to R. It uses [ggplot2](https://ggplot2.tidyverse.org/)
to draw the plots, so you can add layers, scales and labels. Supported arguments,
statistical options and rendering details vary by function.

```r
install.packages("reaborn")
library(reaborn)
```

Or install the development version from GitHub:

```r
# install.packages("remotes")
remotes::install_github("shawntz/reaborn")
```

## Using seaborn-style calls in R

`library(reaborn)` installs a default theme and palette globally. It also
provides `sns.` aliases and the literals `True`, `False` and `None`.

```r
penguins <- load_dataset("penguins")

sns.scatterplot(data = penguins, x = "bill_length_mm", y = "bill_depth_mm",
                hue = "species")

sns.histplot(data = penguins, x = "flipper_length_mm", hue = "species",
             multiple = "stack", kde = True)
```

You can also omit the `sns.` prefix.

```r
scatterplot(data = penguins, x = "bill_length_mm", y = "bill_depth_mm", hue = "species")
```

## reaborn plots are ggplots

For example, add ggplot2 components to a scatter plot.

```r
scatterplot(data = penguins, x = "bill_length_mm", y = "bill_depth_mm", hue = "species") +
  ggplot2::facet_wrap(~island) +
  ggplot2::scale_x_log10() +
  ggplot2::labs(title = "Penguin bills")
```

## Weighted means and computed facets (development version)

Supply a numeric column name or one weight per original row. The following
example estimates the mean tip by day, weighting each bill by party size.
The facet groups are computed before the estimates.

```r
tips <- load_dataset("tips")
pointplot(tips, "day", "tip", weights = "size",
          errorbar = list("ci", 90), seed = 42) +
  ggplot2::facet_wrap(ggplot2::vars(large_party = size >= 3))
```

Weights work with `pointplot()`, `barplot()`, `lineplot()` and the corresponding
`catplot()` and `relplot()` kinds. Use `estimator = "mean"` and leave `units`
unset. Use `errorbar = NULL` for estimates alone or `"ci"` for a 95% interval.
Each bootstrap draw samples rows uniformly with replacement and keeps values
and weights paired. See `?pointplot` for missing values and zero weights.

## What's implemented

| Module | Functions |
|---|---|
| Relational | `scatterplot` `lineplot` `relplot` |
| Distributions | `histplot` `kdeplot` `ecdfplot` `rugplot` `displot` |
| Categorical | `boxplot` `violinplot` `boxenplot` `stripplot` `swarmplot` `barplot` `pointplot` `countplot` `catplot` |
| Regression | `regplot` `residplot` `lmplot` |
| Matrix | `heatmap` `clustermap` |
| Grids | `pairplot` `jointplot` `FacetGrid` |
| Misc | `palplot` `dogplot` |
| Palettes | `color_palette` `hls_palette` `husl_palette` `cubehelix_palette` `light_palette` `dark_palette` `diverging_palette` `blend_palette` `mpl_palette` `set_color_codes` … |
| Theming | `set_theme` `set_style` `set_context` `axes_style` `plotting_context` `despine` `move_legend` … |

## Python → R conversion notes

The built-in palettes and themes use values drawn from seaborn. R and Python
use different random number generators, so bootstrap intervals can differ
even with the same seed. Check the R help for each function's supported options.

| Python | R |
|---|---|
| `sns.scatterplot(...)` | works as-is (`sns.scatterplot`) |
| `data=df, x="col", hue="g"` | works as-is (named args, string columns) |
| `True` / `False` / `None` | bound for you, or write `TRUE` / `FALSE` / `NULL` |
| `[1, 2, 3]` (list) | `c(1, 2, 3)` |
| `{"a": 1}` (dict) | `list(a = 1)` |
| `(1, 2)` (tuple) | `c(1, 2)` |
| `df.col` | `df$col` |

## License

BSD 3-Clause (matching seaborn). seaborn is © Michael Waskom.
