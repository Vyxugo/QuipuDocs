# Normalize a template field name

Converts text to lowercase snake_case, removing Spanish accents and
replacing non-alphanumeric sequences with underscores. This
normalization allows a column such as `Institución` to match
`{{institucion}}`.

## Usage

``` r
normalize_field_name(x)
```

## Arguments

- x:

  A character vector of field or column names.

## Value

A character vector containing normalized names.

## Examples

``` r
normalize_field_name(c("Institución", "Cargo del firmante"))
#> [1] "institucion"        "cargo_del_firmante"
```
