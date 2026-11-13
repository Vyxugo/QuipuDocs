
# quipu <img src="docs/image/quipu-.png" align="right" height="139" alt="quipu logo"/>

The **quipu** package is an open-source R package that creates one document (Word, PDF or image) for each row of a spreadsheet. It uses Word templates with `{{field}}` placeholders, or a background image with text and QR codes placed by the user. The *quipus* were the messengers of the Inca: they carried every message to its recipient. This package does the same with your **letters, official documents and certificates**.

## Installation

To install the development version directly from GitHub, it is recommended to use pak:

```r
if (!requireNamespace("pak", quietly = TRUE)) {
  install.packages("pak")
}

pak::pkg_install("Vyxugo/quipu")
```

After installation, load the package:

```r
library(quipu)
```

Word has one PDF preview, converted locally with LibreOffice. If it is missing, Chasqui offers a one-time **Configure PDF engine** action in the Addin on local Windows machines with WinGet. It asks permission before installing; Windows may require administrator approval. On other machines or without WinGet, install LibreOffice separately. Word's layout can differ slightly from LibreOffice's PDF output.

## Aplicación local (fase 1 de desarrollo)

Instala el paquete desde R y abre la aplicación sin utilizar un servidor de pago:

```r
pak::pkg_install("Vyxugo/quipu@develop")
quipu::quipu()
```

Para probar la carpeta corregida antes de publicarla:

```r
pak::local_install(".", dependencies = NA)
quipu::quipu()
```

<<<<<<< HEAD
Los ejemplos se empaquetan y están disponibles mediante `quipu::quipu_ejemplos()`.
LibreOffice solo se necesita para convertir DOCX a PDF y previsualizar Word de forma exacta.
=======
Los ejemplos se empaquetan y están disponibles mediante `chasqui::chasqui_ejemplos()`.
La previsualización de Word usa solo PDF, convertido localmente con LibreOffice. En Windows con WinGet, Chasqui ofrece configurarlo desde Addins con autorización; no lo descarga durante la instalación del paquete R. El PDF puede presentar pequeñas diferencias respecto a Microsoft Word.
>>>>>>> 15ebe95 (fix: estabilizar previsualizacion PDF de Word)

## Quick start

```r
quipu()

ej    <- quipu_ejemplos()
datos <- leer_datos(file.path(ej, "datos_ejemplo.xlsx"), hoja = "oficios")
plant <- file.path(ej, "oficio_invitacion.docx")

cp    <- campos_plantilla(plant)
m     <- lapply(setNames(cp, cp), function(x) list(origen = "columna", valor = x))
tabla <- mapear_datos(datos, cp, m)

generar_lote(tabla, plant, "salida", formatos = c("docx", "pdf"),
             patron_nombre = "Oficio_{{numero}}_{{nombre}}", comprimir = TRUE)
```

## Word field rendering (development 0.3.0)

Word template placeholders have separate **Source** and **Render as** selectors.
Choose **Text**, **QR code** or **Image** independently for every field, even
when fields use the same dataset column. Existing `{{qr_enlace}}` templates
still default to QR.

In phase 6, **Image** fields accept direct HTTPS URLs, local PNG/JPEG/WebP files
or supported Excel images stored inside cells. For an image field within a
Word rectangle, rounded rectangle or ellipse, quipu preserves the shape
dimensions and border while replacing its fill.

Outside shapes, choose image width and height (cm). **Fit** shows the entire
picture; **Fill** crops the center to avoid stretching. Images are retrieved
only during preview/generation. Saved settings preserve each field's render
type and framing mode; older configurations remain readable.

## QR codes from your database

Put a field that starts with `qr` (for example `{{qr_enlace}}`) in your Word
template, even inside a box or a table. quipu replaces it with a QR image
built from the link in each row. If a template has no QR field, nothing changes.

```r
generar_qr("https://vyxugo.github.io/quipu/", "qr.png")
generar_lote(tabla, plant, "salida", qr_tam_cm = 3)
```

## Functions

| Function | Purpose |
|---|---|
| `quipu()` | open the app |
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

## Embedded Excel images (phase 4)

Excel **Place in Cell** images are recognized by OOXML metadata, not by the
ordering of files in `xl/media/`. `leer_datos()` preserves rows containing
only an embedded image, and exposes a `quipu_embedded_images` attribute
that links the original sheet and cell to the corresponding data row.

The Shiny data preview marks image cells as `[Embedded image]`, but does not
load the binary.

```r
cache <- quipu::crear_cache_imagenes()
manifest <- quipu::leer_imagenes_excel("workbook.xlsx", hoja = 1)
images <- quipu::leer_imagenes_excel(
  "workbook.xlsx", hoja = 1, extraer = TRUE, cache_dir = cache
)
quipu::limpiar_cache_imagenes(cache)
```

Binary extraction is **on demand**. This phase does not support legacy
floating pictures or online `IMAGE()` formulas. Word image insertion is
implemented in phase 6 for supported cells.

## Google Sheets images (phase 5 — supported URL workflow)

Google Sheets is read with `googlesheets4` using the user's normal Google
sign-in for private spreadsheets.

For photos, store a **direct HTTPS image URL as text in each cell**
(for example, in a column named `imagen`). quipu preserves the URLs as data;
the phase-3 resource resolver downloads and validates the image only during
Word preview or generation.

In Word, choose that column as **Source** and **Image** as **Render as**.

Google Sheets pictures inserted directly in a cell (`CellImage`), floating
pictures, and `=IMAGE(...)` formulas are not supported by the current Shiny
workflow. `googlesheets4` may return `NA` for such cells. For native embedded
images, use an Excel `.xlsx` file supported by the phase-4 reader.

```r
datos <- quipu::leer_datos(
  sheet_url, hoja = "Hoja 1", privada = TRUE
)
```

No photographs are downloaded when reading the spreadsheet.

**Deferred experiment:** `R/sheets_cell_images.R`,
`inst/apps_script/` and `dev/FASE5_SHEETS.md` retain the prototype Apps Script
OAuth bridge for possible future development. It is not enabled in Shiny,
requires separate administrator configuration, and has not passed live
integration testing. No Google Cloud or Apps Script configuration is
required for the supported URL workflow.

## Authors

- **Victor-Hugo Baldera-Chapoñan**, author and maintainer ([ORCID](https://orcid.org/0009-0003-4321-7103))
- **Yoel Diaz-Saucedo**, author and maintainer ([ORCID](https://orcid.org/0009-0003-9765-136X))
- **Flavio Lozano-Isla**, author ([ORCID](https://orcid.org/0000-0002-0714-669X)), creator of [huito](https://huito.inkaverse.com/)
