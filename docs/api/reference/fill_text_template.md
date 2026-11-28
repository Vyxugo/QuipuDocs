# Replace fields in a text template

Replaces each `{{field}}` placeholder with its matching named value.
Field names are normalized before matching. Missing and `NA` values
become empty strings; other replacement text is inserted literally.

## Usage

``` r
fill_text_template(text, values)
```

## Arguments

- text:

  A character vector containing template text.

- values:

  A named list or named atomic vector of scalar values.

## Value

A character vector of completed text.

## Examples

``` r
fill_text_template("Hello {{Name}}!", list(name = "Ana"))
#> [1] "Hello Ana!"
```
