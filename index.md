# chasqui

The **chasqui** package is an open-source R package that creates one
document (Word, PDF or image) for each row of a spreadsheet. It uses
Word templates with `{{field}}` placeholders, or a background image with
text and QR codes placed by the user. The *chasquis* were the messengers
of the Inca: they carried every message to its recipient. This package
does the same with your **letters, official documents and
certificates**.

## Installation

To install the development version directly from GitHub, it is
recommended to use pak:

``` r

if (!requireNamespace("pak", quietly = TRUE)) {
  install.packages("pak")
}

pak::pkg_install("Vyxugo/chasqui")
```

After installation, load the package:

``` r

library(chasqui)
```

LibreOffice (free) is only needed for the exact preview and for PDF
output from Word.

## Quick start

``` r

chasqui_app()   # opens the Shiny app in your browser
```

Or from code:

``` r

ej    <- chasqui_ejemplos()
datos <- leer_datos(file.path(ej, "datos_ejemplo.xlsx"), hoja = "oficios")
plant <- file.path(ej, "oficio_invitacion.docx")

cp    <- campos_plantilla(plant)
m     <- lapply(setNames(cp, cp), function(x) list(origen = "columna", valor = x))
tabla <- mapear_datos(datos, cp, m)

generar_lote(tabla, plant, "salida", formatos = c("docx", "pdf"),
             patron_nombre = "Oficio_{{numero}}_{{nombre}}", comprimir = TRUE)
```

## QR codes from your database

Put a field that starts with `qr` (for example `{{qr_enlace}}`) in your
Word template, even inside a box or a table. Chasqui replaces it with a
QR image built from the link in each row. If a template has no QR field,
nothing changes.

``` r

generar_qr("https://vyxugo.github.io/chasqui/", "qr.png")   # a single QR image
generar_lote(tabla, plant, "salida", qr_tam_cm = 3)         # {{qr_enlace}} -> 3 cm QR
```

## Functions

| Function | Purpose |
|----|----|
| [`chasqui_app()`](https://vyxugo.github.io/chasqui/reference/chasqui_app.md) | open the app |
| [`leer_datos()`](https://vyxugo.github.io/chasqui/reference/leer_datos.md), [`datos_desde_texto()`](https://vyxugo.github.io/chasqui/reference/datos_desde_texto.md) | read Excel / CSV / Google Sheets / pasted text |
| [`campos_plantilla()`](https://vyxugo.github.io/chasqui/reference/campos_plantilla.md), [`validar_datos()`](https://vyxugo.github.io/chasqui/reference/validar_datos.md) | template fields and missing columns |
| [`mapeo_automatico()`](https://vyxugo.github.io/chasqui/reference/mapeo_automatico.md), [`mapear_datos()`](https://vyxugo.github.io/chasqui/reference/mapear_datos.md) | choose a column or a typed value for each field |
| [`guardar_config()`](https://vyxugo.github.io/chasqui/reference/guardar_config.md), [`leer_config()`](https://vyxugo.github.io/chasqui/reference/leer_config.md) | save / load that mapping |
| [`editar_campos_docx()`](https://vyxugo.github.io/chasqui/reference/editar_campos_docx.md) | rename, remove or add fields in a Word file |
| [`generar_qr()`](https://vyxugo.github.io/chasqui/reference/generar_qr.md), [`es_campo_qr()`](https://vyxugo.github.io/chasqui/reference/es_campo_qr.md) | QR codes from links |
| [`vista_previa_docx()`](https://vyxugo.github.io/chasqui/reference/vista_previa_docx.md), [`vista_html_docx()`](https://vyxugo.github.io/chasqui/reference/vista_html_docx.md), [`parrafos_docx()`](https://vyxugo.github.io/chasqui/reference/parrafos_docx.md) | preview a Word file before generating |
| [`generar_lote()`](https://vyxugo.github.io/chasqui/reference/generar_lote.md), [`generar_uno()`](https://vyxugo.github.io/chasqui/reference/generar_uno.md) | create the documents |
| [`rellenar_docx()`](https://vyxugo.github.io/chasqui/reference/rellenar_docx.md), [`docx_a_pdf()`](https://vyxugo.github.io/chasqui/reference/docx_a_pdf.md), [`docx_a_png()`](https://vyxugo.github.io/chasqui/reference/docx_a_png.md), [`buscar_soffice()`](https://vyxugo.github.io/chasqui/reference/buscar_soffice.md) | Word engine |
| [`diseno_imagen()`](https://vyxugo.github.io/chasqui/reference/diseno_imagen.md), [`renderizar_imagen()`](https://vyxugo.github.io/chasqui/reference/renderizar_imagen.md), [`guardar_diseno()`](https://vyxugo.github.io/chasqui/reference/guardar_diseno.md), [`leer_diseno()`](https://vyxugo.github.io/chasqui/reference/leer_diseno.md), [`imagen_a_pdf()`](https://vyxugo.github.io/chasqui/reference/imagen_a_pdf.md) | image certificates |

Automatic fields: `{{hoy}}` (today’s date in Spanish) and `{{n}}` (row
number).

## Authors

- **Victor-Hugo Baldera-Chapoñan**, author, maintainer
  ([ORCID](https://orcid.org/0009-0003-4321-7103))
- **Flavio Lozano-Isla**, author
  ([ORCID](https://orcid.org/0000-0002-0714-669X)), creator of
  [huito](https://huito.inkaverse.com/)
- **Yoel Diaz-Saucedo**, author
  ([ORCID](https://orcid.org/0009-0003-9765-136X))
