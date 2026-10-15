# QR codes

A field whose name is `qr` or starts with `qr_` is not written as text:
it becomes a QR image made with the value of the field, usually a link
that comes from a column of your table.

## In a Word template

Write `{{qr_enlace}}` where the QR should appear. It also works inside a
box, a table or a text box.

``` r

cp <- campos_plantilla(plant)
m  <- lapply(setNames(cp, cp), function(x) list(origen = "columna", valor = x))
m$qr_enlace <- list(origen = "columna", valor = "enlace")   # column with the links
tabla <- mapear_datos(datos, cp, m)
generar_lote(tabla, plant, "salida", qr_tam_cm = 3)
```

If the column is called `enlace`, `link` or `url`, it is assigned
automatically. A template without QR fields works exactly as before.

## In an image certificate

``` r

diseno_imagen("{{enlace}}", x = 15, y = 77, tam = 95, tipo = "qr")
```

## A single QR image

``` r

generar_qr("https://vyxugo.github.io/chasqui/", "qr.png", tam = 400)
```
