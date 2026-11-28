# Format a Quipu condition for the user's selected language

External errors are deliberately not shown verbatim to users: they are
represented by a generic localized message. Log their technical details
separately when diagnosing failures.

## Usage

``` r
format_quipu_condition(condition, language = "en")
```

## Arguments

- condition:

  A condition object returned by
  [`tryCatch()`](https://rdrr.io/r/base/conditions.html) or a handler.

- language:

  The current session language, `"en"` or `"es"`.

## Value

A translated, user-facing character string.
