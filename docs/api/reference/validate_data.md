# Validate table columns against template fields

Field names are compared after normalization. Automatic fields `hoy` and
`n` do not require source columns; they are template identifiers.

## Usage

``` r
validate_data(data, fields)
```

## Arguments

- data:

  A `data.frame` of document values.

- fields:

  A character vector of template fields.

## Value

A list containing `ok`, `missing`, and `unused`.

## Examples

``` r
validate_data(data.frame(name = "Ana"), c("name", "city"))
#> $ok
#> [1] FALSE
#> 
#> $missing
#> [1] "city"
#> 
#> $unused
#> character(0)
#> 
```
