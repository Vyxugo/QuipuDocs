# Crea un elemento de texto para el diseno de una imagen

Las posiciones `x` e `y` son porcentajes del ancho y del alto (0-100) y
marcan el centro del texto (o su borde izquierdo/derecho segun
`alineacion`). El texto puede llevar campos:
`"Se otorga a {{participante}}"`.

## Usage

``` r
diseno_imagen(
  texto,
  x = 50,
  y = 50,
  tam = 24,
  color = "#000000",
  alineacion = c("centro", "izquierda", "derecha"),
  fuente = "serif",
  negrita = FALSE,
  cursiva = FALSE,
  ancho = 0,
  tipo = c("texto", "qr")
)
```

## Arguments

- texto:

  texto fijo y/o con campos ...

- x, y:

  posicion en porcentaje

- tam:

  tamano de letra (relativo: 40 = grande, 20 = normal sobre 1000 px de
  ancho)

- color:

  color en hexadecimal

- alineacion:

  "centro", "izquierda" o "derecha"

- fuente:

  "serif", "sans" o "mono" (o el nombre de una fuente instalada)

- negrita, cursiva:

  TRUE/FALSE

- ancho:

  ancho maximo del bloque en % (0 = sin ajuste de linea)

- tipo:

  `"texto"` (por defecto) o `"qr"`. Un elemento QR dibuja un codigo QR
  con el contenido de `texto` (normalmente un campo con enlaces:
  `"{{enlace}}"`); `x` e `y` son su centro, `tam` su lado (misma escala
  que el texto: 100 = 10% del ancho) y `color` el de los cuadritos.
