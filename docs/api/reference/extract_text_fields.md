# Extract fields from a text template

Finds placeholders surrounded by double braces, such as `{{full_name}}`.
Names are normalized, repeated fields are returned once, and the
original order of appearance is preserved.

## Usage

``` r
extract_text_fields(text)
```

## Arguments

- text:

  A character vector containing template text.

## Value

A character vector of unique normalized field names.

## Examples

``` r
extract_text_fields("Hello {{Name}}, from {{Institution}}.")
#> [1] "name"        "institution"
```
