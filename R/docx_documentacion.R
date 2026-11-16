#' Parts of a docx that can contain text
#'
#' @name .partes_texto
#' @noRd
NULL

#' Fields `{{...}}` of a Word template
#'
#' Reads the text of the .docx and lists the fields it contains.
#'
#' @param plantilla Path to a .docx.
#' @return Vector with the (normalized) field names.
#'
#' @name campos_plantilla
#' @usage campos_plantilla(plantilla)
#' @export
#'
#' @examples
#'
#' library(quipu)
#'
#' plantilla <- list.files(quipu_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#'
#' campos_plantilla(plantilla)
NULL

#' Replace text inside a paragraph even if Word split it into several runs
#'
#' `localizar(texto)` returns `list(ini, largo)` and `valor_de(texto_encontrado)`
#' returns the new text.
#'
#' @name .reemplazar_en_parrafo
#' @noRd
NULL

#' Replace the fields of a paragraph by their values
#'
#' QR fields are left as a mark `@@CHQR1@@` that is later replaced by the image.
#'
#' @name .reemplazar_parrafo
#' @noRd
NULL

#' Change the fields of a Word template: rename, remove or add
#'
#' Creates a copy of the Word file with the changes and leaves the original
#' untouched.
#'
#' @param plantilla Path to the starting .docx.
#' @param salida Path of the new .docx.
#' @param renombrar Named vector: `c(fecha = "lugar")` changes `{{fecha}}` into
#'   `{{lugar}}`.
#' @param quitar Fields to delete from the document, e.g. `c("expediente")`.
#' @param agregar List `list(buscar = "Chachapoyas,", campo = "ciudad")`: every
#'   time that text appears in the Word it is replaced by `{{ciudad}}`.
#' @return List with `salida` and `cambios` (how many times something was
#'   changed).
#'
#' @name editar_campos_docx
#' @usage editar_campos_docx(plantilla, salida, renombrar = NULL,
#'   quitar = NULL, agregar = NULL)
#' @export
#'
#' @examples
#'
#' library(quipu)
#'
#' plantilla <- list.files(quipu_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#'
#' editar_campos_docx(plantilla, tempfile(fileext = ".docx"),
#'                    agregar = list(buscar = "Chachapoyas,", campo = "ciudad"))
NULL

#' Run `<w:r>` holding the QR image
#'
#' The relationship `rIdChQR<idx>` points to `word/media/chasqui_qr<idx>.png`.
#'
#' @name .xml_run_qr
#' @noRd
NULL

#' Replace each mark `@@CHQR1@@` by an image
#'
#' Text after the field continues in a new run with the same format. Returns how
#' many QR codes were placed.
#'
#' @name .insertar_qr
#' @noRd
NULL

#' Register the images in `word/_rels/document.xml.rels` and in `[Content_Types].xml`
#'
#' @name .registrar_qr
#' @noRd
NULL

#' Fill a Word template with the values of one row
#'
#' Replaces every `{{field}}` in body, headers and footers, keeping the template
#' format. Fields named `qr` or `qr_*` default to QR images. Use `render_as`
#' to represent any named field as Text, QR or Image independently of its name.
#' Image fields accept public HTTPS URLs and PNG/JPEG/WebP files. In-cell
#' Excel images are resolved from preserved workbook metadata when rows are
#' produced through `leer_datos()`, `mapear_datos()` and `valores_fila()`.
#' Rectangles, rounded rectangles and ellipses use their existing bounding
#' geometry. Images outside shapes keep their original aspect ratio, using a
#' configurable width for each field, bounded by page dimensions and margins.
#' Image retrieval happens during generation, not data loading.
#'
#' @param plantilla Path to the .docx template.
#' @param valores Named list: `list(nombre = "Ana", cargo = "Gerente")`.
#' @param salida Path of the .docx to create.
#' @param qr_tam_cm Side of inline QR codes, in centimeters; QR codes in
#'   supported Word shapes use the figure size.
#' @param qr_fondo QR background: `"white"` (default) or `"transparent"`.
#'   Transparent QR requires a light, uniform background for scanning.
#' @param qr_color Foreground QR modules, e.g. `"#000000"`.
#' @param qr_borde QR shape outline: `"match"` (default: match background),
#'   `"template"` (keep existing shape styling), or `"none"`.
#' @param render_as Optional named field types: `"text"`, `"qr"`, or
#'   `"image"`. Without it, old `qr_*` naming behavior is preserved.
#' @param image_fit Default fitting inside Word shapes (`"fit"` or `"fill"`).
#' @param image_width_cm Default width outside Word shapes (cm), normally 5.
#'   Each field can override this with `image_options[[field]]$width_cm`.
#' @param image_height_cm Optional maximum height (cm) for inline images;
#'   `NULL` uses the template's page height. Never distorts the image.
#' @param image_options Optional named list with per-field options: `fit`
#'   for Word shapes; `width_cm` and optional `max_height_cm` for inline images.
#'   Example: `list(foto = list(width_cm = 5), oval = list(fit = "fill"))`.
#' @param image_cache_dir Optional private cache from `crear_cache_imagenes()`.
#'   If omitted, a cache is created and removed for this call.
#' @param allow_local_images Allow local file paths (default `TRUE` for direct
#'   R calls). The Shiny application always disables arbitrary local paths.
#' @return The path `salida`, invisibly.
#'
#' @param preserve_unassigned Field names retained unchanged when creating a
#'   preview DOCX; default `character()` leaves exported documents unchanged.
#' @name rellenar_docx
#' @usage rellenar_docx(plantilla, valores, salida,
#'   qr_tam_cm = 3, qr_fondo = "white",
#'   qr_color = "#000000", qr_borde = "match", render_as = NULL,
#'   image_fit = "fit", image_width_cm = 5, image_height_cm = NULL,
#'   image_options = NULL, image_cache_dir = NULL,
#'   allow_local_images = TRUE, preserve_unassigned = character())
#' @export
#'
#' @examples
#'
#' library(quipu)
#'
#' plantilla <- list.files(quipu_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#'
#' rellenar_docx(plantilla, list(nombre = "Ana"), tempfile(fileext = ".docx"))
NULL

#' Legacy LibreOffice discovery (retired)
#'
#' Preserved only to avoid breaking scripts that call this name. Quipu does
#' not search for or launch LibreOffice, so this function always returns `""`.
#'
#' @param ruta Historical argument, ignored.
#' @param estricto Historical argument, ignored.
#' @return An empty string.
#' @name buscar_soffice
#' @usage buscar_soffice(ruta = NULL, estricto = FALSE)
#' @export
NULL

#' Convert DOCX files to PDF with dxpdf
#'
#' Microsoft Word automation and LibreOffice were retired. Older named
#' arguments remain in the signature but do not activate former engines.
#'
#' @param archivos Vector of DOCX paths.
#' @param dir_salida Output folder.
#' @param motor `"dxpdf"` or `"auto"` (also resolves only to dxpdf).
#' @param soffice Historical parameter, ignored.
#' @param permitir_word Historical parameter, ignored.
#' @param word_timeout Historical parameter, ignored. Use the option
#'   `quipu.dxpdf_timeout` for dxpdf processing limits.
#' @return Paths of the PDF files created.
#' @name docx_a_pdf
#' @usage docx_a_pdf(archivos, dir_salida = dirname(archivos[1]),
#'   motor = "auto", soffice = NULL, permitir_word = FALSE,
#'   word_timeout = NULL)
#' @export
NULL

#' Detect dxpdf for DOCX-to-PDF conversion
#'
#' Only dxpdf is supported. A legacy engine name returns `""`.
#'
#' @param motor `"auto"`, `"dxpdf"`, or an unsupported historical name.
#' @param soffice Historical argument, ignored.
#' @param permitir_word Historical argument, ignored.
#' @return `"dxpdf"` when installed, otherwise `""`.
#' @name detectar_motor_pdf
#' @usage detectar_motor_pdf(motor = "auto", soffice = NULL, permitir_word = FALSE)
#' @export
NULL

#' Convert the first page of a Word document to PNG via dxpdf
#'
#' First makes a PDF with dxpdf, then uses `pdftoppm` or the PDF raster support
#' of magick. No Microsoft Word/LibreOffice is used.
#'
#' @param archivo Path of a single DOCX.
#' @param dir_salida Destination folder.
#' @return Path to the PNG file, or an explicit conversion error.
#' @name docx_a_png
#' @usage docx_a_png(archivo, dir_salida = dirname(archivo))
#' @export
NULL

#' Text of each paragraph of a Word file
#'
#' Returns the paragraphs of the body and of the tables, in order.
#'
#' @param plantilla Path to a .docx.
#' @return Character vector, one element per paragraph.
#'
#' @name parrafos_docx
#' @usage parrafos_docx(plantilla)
#' @export
#'
#' @examples
#'
#' library(quipu)
#'
#' plantilla <- list.files(quipu_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#'
#' parrafos_docx(plantilla)
NULL

#' Quick HTML preview of a filled Word file
#'
#' Does not need LibreOffice: shows the text of the document with the data filled
#' in and highlighted. It does not reproduce logos or fonts.
#'
#' @param plantilla Path to a .docx.
#' @param valores Named list (for example `valores_fila(datos, 1)`).
#' @param render_as Optional named Text/QR/Image field types.
#' @param image_options Optional per-field image options for the schematic
#'   preview labels (shape Fit/Fill or inline width).
#' @return HTML text.
#'
#' @param preserve_unassigned Unassigned marker names to show literally
#'   instead of the usual empty-field label.
#' @name vista_html_docx
#' @usage vista_html_docx(plantilla, valores, render_as = NULL,
#'   image_options = NULL, preserve_unassigned = character())
#' @export
#'
#' @examples
#'
#' library(quipu)
#'
#' plantilla <- list.files(quipu_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#'
#' vista_html_docx(plantilla, list(nombre = "Ana"))
NULL

#' Exact preview of a filled Word file
#'
#' Fills the template with `valores`, converts with dxpdf and draws its first
#' page as PNG using pdftoppm or magick. PDF pagination may differ from Word.
#'
#' @param plantilla Path to a .docx.
#' @param valores Named list.
#' @param qr_tam_cm Side of the QR codes in centimeters.
#' @param qr_fondo QR background: `"white"` or `"transparent"`.
#' @param qr_color Foreground QR modules, e.g. `"#000000"`.
#' @param qr_borde QR shape outline: `"match"`, `"template"`, or `"none"`.
#' @return Path of a temporary PNG or a conversion error.
#'
#' @param render_as Optional named Text/QR/Image field types.
#' @param image_fit Default `"fit"` or `"fill"` for shapes.
#' @param image_width_cm Image width outside shapes in centimeters.
#' @param image_height_cm Optional maximum inline height (cm), or `NULL`.
#' @param image_options Per-field shape `fit`, `preserve_shape_border` (default
#'   `FALSE` only for dynamic Image shapes), inline `width_cm` and optional
#'   `max_height_cm`.
#' @param image_cache_dir Optional private image cache.
#' @param allow_local_images Whether local paths are accepted (`TRUE` by default).
#'
#' @name vista_previa_docx
#' @usage vista_previa_docx(plantilla, valores,
#'   qr_tam_cm = 3, qr_fondo = "white",
#'   qr_color = "#000000", qr_borde = "match", render_as = NULL,
#'   image_fit = "fit", image_width_cm = 5, image_height_cm = NULL,
#'   image_options = NULL, image_cache_dir = NULL,
#'   allow_local_images = TRUE)
#' @export
#'
#' @examples
#'
#' library(quipu)
#'
#' plantilla <- list.files(quipu_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#'
#' if (nzchar(detectar_motor_pdf("dxpdf"))) vista_previa_docx(plantilla, list(nombre = "Ana"))
NULL

