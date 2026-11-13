# Rellena una plantilla Word con los valores de una fila

Cambia cada campo del cuerpo, encabezado y pie de pagina, conservando el
formato (negrita, tamano, tipo de letra) de la plantilla.

## Usage

``` r
rellenar_docx(plantilla, valores, salida, qr_tam_cm = 3)
```

## Arguments

- plantilla:

  ruta a la plantilla .docx

- valores:

  lista con nombre: `list(nombre = "Ana", cargo = "Gerente")`

- salida:

  ruta del .docx a crear

- qr_tam_cm:

  lado de los codigos QR, en centimetros

## Value

la ruta `salida` (invisible)

## Details

Los campos cuyo nombre empieza con `qr` (`{{qr_enlace}}`) se cambian por
la imagen de un codigo QR hecho con el valor del campo (un enlace, por
ejemplo). Puedes poner el campo dentro de un cuadro, una tabla o un
cuadro de texto del Word: la imagen aparece en ese lugar. Los QR se
colocan en el cuerpo del documento (en encabezado y pie el campo `qr`
queda vacio).
