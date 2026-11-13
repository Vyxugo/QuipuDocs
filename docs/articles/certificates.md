# Image certificates

Use a background image (PNG or JPG) and place the text where you want.
Positions are percentages of the image, so the design works at any
resolution.

``` r

library(chasqui)
ej   <- chasqui_ejemplos()
els  <- leer_diseno(file.path(ej, "certificado_diseno.json"))
datos <- leer_datos(file.path(ej, "datos_ejemplo.xlsx"), hoja = "certificados")

generar_lote(datos, file.path(ej, "certificado_fondo.png"), "salida",
             formatos = c("png", "pdf"), elementos = els, comprimir = TRUE)
```

A new text element:

``` r

diseno_imagen("{{participante}}", x = 50, y = 45, tam = 38, negrita = TRUE)
```
