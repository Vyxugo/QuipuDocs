# Translate a Quipu message

Keys are language-independent and defined in the bundled JSON
catalogues. Pass the session language explicitly when translating
user-facing text in Shiny. Do not store a per-user language in global R
options.

## Usage

``` r
translate_quipu(key, language = "en", ...)
```

## Arguments

- key:

  A message key, such as `"errors.empty_template_fields"`.

- language:

  Either `"en"` (default) or `"es"`.

- ...:

  Values for positional
  [`sprintf()`](https://rdrr.io/r/base/sprintf.html) placeholders.

## Value

A translated character string.
