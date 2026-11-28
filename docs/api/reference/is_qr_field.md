# Identify QR template fields

A field is recognized as a QR field when its normalized name is `qr` or
begins with `qr_`. For example, `QR Web` becomes `qr_web` and matches.

## Usage

``` r
is_qr_field(fields)
```

## Arguments

- fields:

  Character vector of template field names.

## Value

A logical vector with one value per input field.

## Examples

``` r
is_qr_field(c("qr", "QR Web", "name"))
#> [1]  TRUE  TRUE FALSE
```
