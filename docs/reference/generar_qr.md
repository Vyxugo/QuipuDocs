# Genera un codigo QR

Crea la imagen de un codigo QR a partir de un enlace o un texto.
Necesita el paquete `qrcode` (`install.packages("qrcode")`).

## Usage

``` r
generar_qr(
  texto,
  archivo = NULL,
  tam = 400,
  color = "#000000",
  fondo = "#FFFFFF",
  margen = 2,
  correccion = c("M", "L", "Q", "H")
)
```

## Arguments

- texto:

  enlace o texto que guarda el QR (por ejemplo
  `"https://vyxugo.github.io/chasqui/"`)

- archivo:

  ruta de un .png donde guardarlo. Si es `NULL` solo devuelve la imagen.

- tam:

  lado de la imagen en pixeles

- color:

  color de los cuadritos (hexadecimal)

- fondo:

  color del fondo (hexadecimal)

- margen:

  cuadritos en blanco alrededor (zona de silencio; 2 o mas para que lo
  lea el celular)

- correccion:

  nivel de correccion de errores: `"L"`, `"M"`, `"Q"` o `"H"`

## Value

un objeto `magick-image` (invisible si se guardo en `archivo`)

## Examples

``` r
if (FALSE) { # \dontrun{
generar_qr("https://vyxugo.github.io/chasqui/", "qr.png")
} # }
```
