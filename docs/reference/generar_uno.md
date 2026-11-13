# Genera un solo documento a partir de un formulario (lista de valores)

Genera un solo documento a partir de un formulario (lista de valores)

## Usage

``` r
generar_uno(plantilla, valores, dir_salida = tempfile("chasqui_uno_"), ...)
```

## Arguments

- plantilla:

  ruta a .docx o imagen

- valores:

  lista con nombre: `list(nombre = "Ana", cargo = "Gerente")`

- dir_salida:

  carpeta de salida

- ...:

  otros argumentos de
  [`generar_lote()`](https://vyxugo.github.io/chasqui/reference/generar_lote.md)
  (formatos, elementos, ...)
