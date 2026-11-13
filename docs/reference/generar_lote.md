# Genera un documento por cada fila de la tabla

Es la funcion principal del paquete. Con una plantilla Word crea
archivos .docx y/o PDF; con una imagen de fondo y un diseno de textos
crea PNG y/o PDF.

## Usage

``` r
generar_lote(
  datos,
  plantilla,
  dir_salida = "salida",
  formatos = NULL,
  patron_nombre = NULL,
  elementos = NULL,
  progreso = NULL,
  comprimir = FALSE,
  qr_tam_cm = 3
)
```

## Arguments

- datos:

  data.frame (ver
  [`leer_datos()`](https://vyxugo.github.io/chasqui/reference/leer_datos.md)),
  una fila por documento

- plantilla:

  ruta a un .docx con campos ... o a una imagen PNG/JPG

- dir_salida:

  carpeta donde se guardan los resultados

- formatos:

  para Word: "docx" y/o "pdf". Para imagen: "png" y/o "pdf"

- patron_nombre:

  nombre de cada archivo, con campos: `"{{n}}_{{nombre}}"`. Por defecto
  usa la columna `archivo` si existe, o el primer campo de nombre.

- elementos:

  diseno de textos (solo plantillas de imagen; ver
  [`diseno_imagen()`](https://vyxugo.github.io/chasqui/reference/diseno_imagen.md))

- progreso:

  funcion opcional `function(i, n)` para barras de progreso

- comprimir:

  si es TRUE tambien crea un .zip con todo

- qr_tam_cm:

  lado de los codigos QR en plantillas Word, en centimetros (campos
  `{{qr_...}}`)

## Value

lista con `archivos`, `errores`, `avisos`, `dir` y `zip`
