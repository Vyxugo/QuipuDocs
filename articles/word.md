# Word templates

Write fields between double braces in your Word file: `{{nombre}}`,
`{{cargo}}`, `{{fecha}}`. Formatting (bold, size, font), headers and
footers are kept.

``` r

library(chasqui)
ej    <- chasqui_ejemplos()
datos <- leer_datos(file.path(ej, "datos_ejemplo.xlsx"), hoja = "oficios")
plant <- file.path(ej, "oficio_invitacion.docx")

campos_plantilla(plant)                # fields found in the template
validar_datos(datos, campos_plantilla(plant))   # columns that are missing
```

## Map fields to columns

``` r

cp <- campos_plantilla(plant)
m  <- lapply(setNames(cp, cp), function(x) list(origen = "columna", valor = x))
m$asunto <- list(origen = "manual", valor = "WORKSHOP INVITATION")
tabla <- mapear_datos(datos, cp, m)
```

## Generate

``` r

generar_lote(tabla, plant, "salida", formatos = c("docx", "pdf"),
             patron_nombre = "Oficio_{{numero}}_{{nombre}}", comprimir = TRUE)
```

PDF output and the exact preview need LibreOffice (free).
