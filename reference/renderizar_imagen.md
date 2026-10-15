# Dibuja el diseno sobre la imagen de fondo

Dibuja el diseno sobre la imagen de fondo

## Usage

``` r
renderizar_imagen(fondo, elementos, valores = list(), ancho_salida = NULL)
```

## Arguments

- fondo:

  ruta a la imagen (PNG/JPG)

- elementos:

  lista de elementos (ver
  [`diseno_imagen()`](https://vyxugo.github.io/chasqui/reference/diseno_imagen.md))

- valores:

  lista con nombre con los datos de una fila

- ancho_salida:

  si se indica, reduce la imagen a ese ancho en pixeles (vista previa)

## Value

objeto `magick-image`
