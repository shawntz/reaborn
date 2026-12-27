# The shared data-assignment engine. Every reaborn plotting function funnels its
# inputs through rb_assign_variables(): it accepts seaborn-style long-form input
# (a data frame plus string column names) OR raw vectors, and returns a tidy
# frame whose columns are named by ROLE (x, y, hue, size, style, units, ...),
# together with each role's original name (for axis/legend labels) and inferred
# variable type. This mirrors seaborn's VectorPlotter.assign_variables.

# Classify a vector the way seaborn's variable_type does: numeric, datetime, or
# categorical. Integers count as numeric (seaborn maps them to continuous hue).
rb_variable_type <- function(x) {
  if (inherits(x, c("Date", "POSIXct", "POSIXt"))) {
    return("datetime")
  }
  if (is.numeric(x)) {
    return("numeric")
  }
  "categorical"
}

# Ordered levels of a categorical variable, matching seaborn categorical_order:
# explicit order wins; factors use their levels; numeric is sorted; everything
# else keeps order of appearance (NOT alphabetical).
rb_categorical_order <- function(x, order = NULL) {
  if (!is.null(order)) {
    return(as.character(order))
  }
  if (is.factor(x)) {
    return(levels(x))
  }
  u <- unique(x[!is.na(x)])
  if (is.numeric(u)) {
    u <- sort(u)
  }
  as.character(u)
}

# A bare string refers to a column. I("label") explicitly requests a
# constant, even if the supplied data contains a column named "label".
rb_is_column_ref <- function(x) {
  is.character(x) && length(x) == 1L && !inherits(x, "AsIs")
}

#' Assign plot variables from data + role references
#'
#' @param data A data frame, or `NULL` when passing vectors directly.
#' @param ... Named role assignments (`x=`, `y=`, `hue=`, ...). A single
#'   string names a column in `data`. Use `I("label")` for a literal string.
#'   Other scalars are repeated. Vectors must match the observation count.
#' @return A list with `data` (tidy frame, columns named by role), `names`
#'   (role -> original variable name), and `types` (role -> variable type).
#' @keywords internal
rb_assign_variables <- function(data = NULL, ...) {
  vars <- list(...)
  vars <- vars[!vapply(vars, is.null, logical(1))]

  cols <- list()
  names_map <- list()
  for (role in names(vars)) {
    v <- vars[[role]]
    if (rb_is_column_ref(v)) {
      if (!v %in% names(data)) {
        stop(
          sprintf(
            "Unknown column '%s' for `%s`. Use I() for a literal string.",
            v,
            role
          ),
          call. = FALSE
        )
      }
      cols[[role]] <- data[[v]]
      names_map[[role]] <- v
    } else {
      if (is.character(v) && inherits(v, "AsIs")) {
        v <- as.character(v)
      }
      cols[[role]] <- v
      names_map[[role]] <- role
    }
  }

  # Only constants may be recycled. as.data.frame() would also recycle
  # shorter vectors whenever their length divides the observation count.
  n <- if (is.data.frame(data)) nrow(data) else max(lengths(cols), 0L)
  for (role in names(cols)) {
    size <- length(cols[[role]])
    if (size == 1L && n != 1L) {
      cols[[role]] <- rep(cols[[role]], n)
    } else if (size != n) {
      stop(
        sprintf(
          "`%s` has length %d, expected %d observations or a scalar.",
          role,
          size,
          n
        ),
        call. = FALSE
      )
    }
  }
  df <- if (length(cols)) {
    as.data.frame(
      cols,
      stringsAsFactors = FALSE,
      optional = TRUE,
      check.names = FALSE
    )
  } else {
    data.frame()
  }
  names(df) <- names(cols)

  types <- lapply(df, rb_variable_type)
  list(data = df, names = names_map, types = types)
}

# Drop rows with NA in any of the given roles (seaborn drops incomplete rows
# before plotting). Returns the filtered frame.
rb_drop_na <- function(df, roles = names(df)) {
  roles <- intersect(roles, names(df))
  if (!length(roles)) {
    return(df)
  }
  keep <- stats::complete.cases(df[roles])
  df[keep, , drop = FALSE]
}
