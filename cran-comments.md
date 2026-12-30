## CRAN submission for reaborn 2.0.0

We chose a major release because code written for 1.0.2 can produce
different estimates, and some previously accepted inputs now raise errors.

* When given weights, point, bar and line plots now compute weighted means
  and resample observations with their weights for bootstrap confidence
  intervals. For values 0 and 10 with weights 1 and 9, `pointplot()` now
  reports 9. Version 1.0.2 reported 5.
* Faceted plots compute summaries, percentages, regression fits and
  distributions from each panel's observations, including when a facet
  expression combines several groups. Grouped regressions now fit each
  hue group separately, and robust residual plots use the robust fit.
* This release corrects histogram binning and normalization, cumulative
  totals, weighted empirical distributions and weighted density estimates.
* Quartile and observation marks now span the width of the violin at
  each value. Clustered heatmaps align annotations, masks and dendrograms
  with the reordered data.

Unknown columns, incompatible vector lengths and unsupported weighted
estimates now raise errors. In variable mappings, use `I("label")` for a
literal string. Exported names and package dependencies are unchanged.

## R CMD check results

`R CMD check --as-cran reaborn_2.0.0.tar.gz` completed with 0 errors,
0 warnings and 0 notes on macOS 27.3 (arm64) with R 4.6.2.
All 1,284 test expectations passed.

## Reverse dependencies

The sole strong reverse dependency on CRAN, `eyeris` 3.3.0, passed
`R CMD check --no-manual` with both reaborn 1.0.2 and 2.0.0. Its test
suite recorded 702 passes, no failures, one warning and ten skips in
each run.
