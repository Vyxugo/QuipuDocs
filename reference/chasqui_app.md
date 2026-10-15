# Abre la aplicacion web de Chasqui

La app vive en `inst/app/` (ui.R, server.R y la carpeta www).

## Usage

``` r
chasqui_app(ejecutar = TRUE, ...)
```

## Arguments

- ejecutar:

  si es TRUE (por defecto) abre la app en el navegador; si es FALSE
  devuelve el objeto `shinyApp` (util para publicar en un servidor).

- ...:

  otros argumentos de
  [`shiny::runApp()`](https://rdrr.io/pkg/shiny/man/runApp.html) (por
  ejemplo `port = 4040`)
