# Launch the Quipu application

Starts the Shiny application bundled in the Quipu package or returns its
application object without running a server.

## Usage

``` r
quipu(run = TRUE, launch.browser = TRUE, ...)
```

## Arguments

- run:

  Whether to start the application (default `TRUE`). Set to `FALSE` to
  obtain a `shiny.appobj` for inspection or testing.

- launch.browser:

  Whether to open the system browser when running.

- ...:

  Additional arguments passed to
  [`shiny::runApp()`](https://rdrr.io/pkg/shiny/man/runApp.html), such
  as `port`.

## Value

The return value of
[`shiny::runApp()`](https://rdrr.io/pkg/shiny/man/runApp.html), or a
`shiny.appobj` when `run = FALSE`.

## Examples

``` r
if (interactive()) quipu()
```
