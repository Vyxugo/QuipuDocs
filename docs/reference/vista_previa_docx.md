# Vista previa exacta de un Word rellenado (imagen de la primera pagina)

Rellena la plantilla con `valores` y la dibuja con LibreOffice, tal como
saldra el documento.

## Usage

``` r
vista_previa_docx(plantilla, valores, qr_tam_cm = 3)
```

## Arguments

- plantilla:

  ruta a un .docx

- valores:

  lista con nombre

- qr_tam_cm:

  lado de los codigos QR en centimetros

## Value

ruta de un PNG temporal (character(0) si LibreOffice no pudo)
