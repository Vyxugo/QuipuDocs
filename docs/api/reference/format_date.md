# Format dates in English or Spanish

Formats dates without relying on the operating system's locale. English
uses `October 13, 2026` or `10/13/2026`; Spanish uses
`13 de octubre de 2026` or `13/10/2026`.

## Usage

``` r
format_date(x, style = "long", language = "en")
```

## Arguments

- x:

  A `Date`, `POSIXt`, or character vector of ISO dates (`YYYY-MM-DD`).

- style:

  Either `"long"` (default) or `"short"`.

- language:

  Either `"en"` (default) or `"es"`.

## Value

A character vector. Missing dates become empty strings.

## Examples

``` r
format_date(as.Date("2026-10-13"))
#> [1] "October 13, 2026"
format_date("2026-10-13", language = "es")
#> [1] "13 de octubre de 2026"
format_date("2026-10-13", style = "short", language = "es")
#> [1] "13/10/2026"
```
