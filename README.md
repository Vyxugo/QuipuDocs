# chasqui <img src="man/figures/logo.png" align="right" height="139" alt="chasqui logo"/>

The **chasqui** package is an open-source R package that creates one document (Word, PDF or image) for each
row of a spreadsheet. It uses Word templates with `{{field}}` placeholders, or a background image with text and
QR codes placed by the user. The *chasquis* were the messengers of the Inca: they carried every message to its
recipient. This package does the same with your **letters, official documents and certificates**.

## Installation

To install the development version directly from GitHub, it is recommended to use pak:

```r
if (!requireNamespace("pak", quietly = TRUE)) {
  install.packages("pak")
}

pak::pkg_install("Vyxugo/chasqui")
```

After installation, load the package:

```r
library(chasqui)
```

LibreOffice (free) is only needed for the exact preview and for PDF output from Word.

## Aplicación local (fase 1 de desarrollo)

Instala el paquete desde R y abre la aplicación sin utilizar un servidor de pago:

```r
pak::pkg_install("Vyxugo/chasqui@develop")  # después de publicar develop
chasqui::chasqui()
```

Para probar la carpeta corregida **antes de publicarla**:

```r
pak::local_install(".", dependencies = NA)
chasqui::chasqui()
```

Los ejemplos se empaquetan y están disponibles mediante `chasqui::chasqui_ejemplos()`.
LibreOffice solo se necesita para convertir DOCX a PDF y previsualizar Word de forma exacta.

## Quick start

```r
chasqui()   # opens the Shiny app in your browser
```

Or from code:

```r
ej    <- chasqui_ejemplos()
datos <- leer_datos(file.path(ej, "datos_ejemplo.xlsx"), hoja = "oficios")
plant <- file.path(ej, "oficio_invitacion.docx")

cp    <- campos_plantilla(plant)
m     <- lapply(setNames(cp, cp), function(x) list(origen = "columna", valor = x))
tabla <- mapear_datos(datos, cp, m)

generar_lote(tabla, plant, "salida", formatos = c("docx", "pdf"),
             patron_nombre = "Oficio_{{numero}}_{{nombre}}", comprimir = TRUE)
```

## Word field rendering (development 0.3.0)

Word template placeholders now have separate **Source** and **Render as** selectors.
Choose **Text** or **QR code** independently for every field, even when two
fields use the same dataset column. Existing `{{qr_enlace}}` templates still
default to QR. **Image** is visible as a future content type; inserting dynamic
Word images requires the phase 6 engine and is not yet available. Saved settings
preserve the selected type, while older settings without `render_as` remain valid.

## QR codes from your database

Put a field that starts with `qr` (for example `{{qr_enlace}}`) in your Word template, even inside a box or a
table. Chasqui replaces it with a QR image built from the link in each row. If a template has no QR field,
nothing changes.

```r
generar_qr("https://vyxugo.github.io/chasqui/", "qr.png")   # a single QR image
generar_lote(tabla, plant, "salida", qr_tam_cm = 3)         # {{qr_enlace}} -> 3 cm QR
```

## Functions

| Function | Purpose |
|---|---|
| `chasqui()` | open the app |
| `leer_datos()`, `datos_desde_texto()` | read Excel / CSV / Google Sheets / pasted text |
| `campos_plantilla()`, `validar_datos()` | template fields and missing columns |
| `mapeo_automatico()`, `mapear_datos()` | choose a column or a typed value for each field |
| `guardar_config()`, `leer_config()` | save / load that mapping |
| `editar_campos_docx()` | rename, remove or add fields in a Word file |
| `generar_qr()`, `es_campo_qr()` | QR codes from links |
| `vista_previa_docx()`, `vista_html_docx()`, `parrafos_docx()` | preview a Word file before generating |
| `generar_lote()`, `generar_uno()` | create the documents |
| `rellenar_docx()`, `docx_a_pdf()`, `docx_a_png()`, `buscar_soffice()` | Word engine |
| `diseno_imagen()`, `renderizar_imagen()`, `guardar_diseno()`, `leer_diseno()`, `imagen_a_pdf()` | image certificates |

Automatic fields: `{{hoy}}` (today's date in Spanish) and `{{n}}` (row number).

## Authors

- **Victor-Hugo Baldera-Chapoñan**, author, maintainer ([ORCID](https://orcid.org/0009-0003-4321-7103))
- **Flavio Lozano-Isla**, author ([ORCID](https://orcid.org/0000-0002-0714-669X)), creator of [huito](https://huito.inkaverse.com/)
- **Yoel Diaz-Saucedo**, author ([ORCID](https://orcid.org/0009-0003-9765-136X))
