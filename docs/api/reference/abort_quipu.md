# Raise a localizable Quipu error

The condition stores a language-neutral message key and its parameters.
Translate it in the Shiny session with
[`format_quipu_condition()`](https://vyxugo.github.io/QuipuDocs/api/reference/format_quipu_condition.md).

## Usage

``` r
abort_quipu(key, ...)
```

## Arguments

- key:

  A message key in the `errors.*` namespace.

- ...:

  Values for placeholders in the translated message.

## Value

Never returns; raises a `quipu_error` condition.
