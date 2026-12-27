#' reaborn: Statistical Data Visualization, the Seaborn Way
#'
#' Create statistical graphics with functions and styling inspired by the
#' Python library seaborn. Extend plots with ggplot2 layers, scales and themes.
#' See [pointplot()] and [lineplot()] for weighted means and bootstrap intervals.
#'
#' @keywords internal
#' @import ggplot2
#' @importFrom grDevices col2rgb rgb colorRamp convertColor
#' @importFrom stats approx
"_PACKAGE"

# Internal package environment: holds the active theme/context state so that
# set_theme() can mutate global look the way seaborn mutates matplotlib rcParams.
.reaborn <- new.env(parent = emptyenv())
