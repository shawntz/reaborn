# Assign plot variables from data + role references

Assign plot variables from data + role references

## Usage

``` r
rb_assign_variables(data = NULL, ...)
```

## Arguments

- data:

  A data frame, or `NULL` when passing vectors directly.

- ...:

  Named role assignments (`x=`, `y=`, `hue=`, ...). A single string
  names a column in `data`. Use `I("label")` for a literal string. Other
  scalars are repeated. Vectors must match the observation count.

## Value

A list with `data` (tidy frame, columns named by role), `names` (role
-\> original variable name), and `types` (role -\> variable type).
