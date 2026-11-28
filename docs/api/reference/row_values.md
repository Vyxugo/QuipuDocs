# Get document values from one table row

Returns normalized field names, blank strings for missing cells, and the
automatic template fields `hoy` (today's date) and `n` (row position).
Embedded-image references are attached separately to avoid replacing
text.

## Usage

``` r
row_values(data, index, language = "en")
```

## Arguments

- data:

  A `data.frame` of document values.

- index:

  One-based row index.

- language:

  Date language, `"en"` or `"es"`.

## Value

A named list of scalar character values.

## Examples

``` r
row_values(data.frame(name = "Ana"), 1, language = "es")
#> $name
#> [1] "Ana"
#> 
#> $hoy
#> [1] "28 de noviembre de 2026"
#> 
#> $n
#> [1] "1"
#> 
```
