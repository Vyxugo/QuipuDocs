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
#' library(chasqui)
#'
#' plantilla <- list.files(chasqui_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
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
#' library(chasqui)
#'
#' plantilla <- list.files(chasqui_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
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
#' library(chasqui)
#'
#' plantilla <- list.files(chasqui_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#'
#' rellenar_docx(plantilla, list(nombre = "Ana"), tempfile(fileext = ".docx"))
NULL

#' Find LibreOffice
#'
#' LibreOffice is only needed to convert Word files to PDF or PNG. The path can
#' be forced with `options(chasqui.soffice = "path/to/soffice")`.
#'
#' @return Path to the executable, or `""` if it is not installed.
#'
#' @name buscar_soffice
#' @usage buscar_soffice()
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' buscar_soffice()
NULL

#' Convert with LibreOffice
#'
#' `formato` is "pdf" or "png" (png = first page). On Linux and Mac, R changes
#' `LD_LIBRARY_PATH`, which breaks LibreOffice, so it is emptied only for this
#' call.
#'
#' @name .soffice_convertir
#' @noRd
NULL

#' Convert Word files to PDF with LibreOffice
#'
#' Needs LibreOffice (see `buscar_soffice()`).
#'
#' @param archivos Vector of .docx paths.
#' @param dir_salida Folder where the PDF files are saved.
#' @return Paths of the PDF files created.
#'
#' @name docx_a_pdf
#' @usage docx_a_pdf(archivos, dir_salida = dirname(archivos[1]))
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' plantilla <- list.files(chasqui_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#'
#' if (nzchar(buscar_soffice())) docx_a_pdf(plantilla, tempdir())
NULL

#' Convert the first page of a Word file to a PNG image with LibreOffice
#'
#' Needs LibreOffice (see `buscar_soffice()`).
#'
#' @param archivo Path of a .docx.
#' @param dir_salida Folder where the PNG is saved.
#' @return Path of the PNG (`character(0)` if it failed).
#'
#' @name docx_a_png
#' @usage docx_a_png(archivo, dir_salida = dirname(archivo))
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' plantilla <- list.files(chasqui_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#'
#' if (nzchar(buscar_soffice())) docx_a_png(plantilla, tempdir())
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
#' library(chasqui)
#'
#' plantilla <- list.files(chasqui_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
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
#' library(chasqui)
#'
#' plantilla <- list.files(chasqui_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#'
#' vista_html_docx(plantilla, list(nombre = "Ana"))
NULL

#' Exact preview of a filled Word file
#'
#' Fills the template with `valores` and draws the first page with LibreOffice,
#' exactly as the document will look.
#'
#' @param plantilla Path to a .docx.
#' @param valores Named list.
#' @param qr_tam_cm Side of the QR codes in centimeters.
#' @param qr_fondo QR background: `"white"` or `"transparent"`.
#' @param qr_color Foreground QR modules, e.g. `"#000000"`.
#' @param qr_borde QR shape outline: `"match"`, `"template"`, or `"none"`.
#' @return Path of a temporary PNG (`character(0)` if LibreOffice failed).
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
#' library(chasqui)
#'
#' plantilla <- list.files(chasqui_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#'
#' if (nzchar(buscar_soffice())) vista_previa_docx(plantilla, list(nombre = "Ana"))
NULL

.ns_w <- c(w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main")

.partes_texto <- function(dir) {
  p <- c(file.path(dir, "word", "document.xml"),
         list.files(file.path(dir, "word"), pattern = "^(header|footer|footnotes|endnotes)[0-9]*\\.xml$",
                    full.names = TRUE))
  p[file.exists(p)]
}

.texto_parrafos <- function(xml) {
  ps <- xml2::xml_find_all(xml, "//w:p", .ns_w)
  vapply(ps, function(p) paste(xml2::xml_text(xml2::xml_find_all(p, ".//w:t", .ns_w)), collapse = ""), character(1))
}

campos_plantilla <- function(plantilla) {
  if (!file.exists(plantilla)) stop("Template not found: ", plantilla, call. = FALSE)
  tmp <- tempfile("chasqui_"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE))
  zip::unzip(plantilla, exdir = tmp)
  txt <- unlist(lapply(.partes_texto(tmp), function(f) .texto_parrafos(xml2::read_xml(f))))
  campos_en_texto(txt)
}

.reemplazar_en_parrafo <- function(p, localizar, valor_de) {
  tn <- xml2::xml_find_all(p, ".//w:t", .ns_w)
  if (!length(tn)) return(invisible(0L))
  textos <- xml2::xml_text(tn)
  completo <- paste(textos, collapse = "")
  loc <- localizar(completo)
  if (!length(loc$ini)) return(invisible(0L))
  chars <- strsplit(completo, "")[[1]]
  nodo_de <- rep(seq_along(textos), nchar(textos))
  salida <- as.list(chars)
  for (k in seq_along(loc$ini)) {
    s <- loc$ini[k]; e <- s + loc$largo[k] - 1
    val <- valor_de(substr(completo, s, e))
    for (q in s:e) salida[[q]] <- ""
    salida[[s]] <- val
  }
  nuevos <- vapply(seq_along(textos), function(i) paste(unlist(salida[nodo_de == i]), collapse = ""), character(1))
  for (i in seq_along(tn)) {
    if (identical(nuevos[i], textos[i])) next
    partes <- strsplit(nuevos[i], "\r?\n")[[1]]
    if (!length(partes)) partes <- ""
    if (grepl("\n$", nuevos[i])) partes <- c(partes, "")
    xml2::xml_set_text(tn[[i]], partes[1])
    xml2::xml_set_attr(tn[[i]], "xml:space", "preserve")
    if (length(partes) > 1) {
      ancla <- tn[[i]]
      for (parte in partes[-1]) {
        br <- xml2::xml_add_sibling(ancla, "w:br", .where = "after")
        ancla <- xml2::xml_add_sibling(br, "w:t", parte, .where = "after")
        xml2::xml_set_attr(ancla, "xml:space", "preserve")
      }
    }
  }
  invisible(length(loc$ini))
}

.sin_loc <- function() list(ini = integer(), largo = integer())

.reemplazar_parrafo <- function(p, valores, qr = list(), image = list(),
                                 preserve_unassigned = character()) {
  .reemplazar_en_parrafo(p,
                         localizar = function(txt) {
                           if (!grepl("{{", txt, fixed = TRUE)) return(.sin_loc())
                           m <- gregexpr(.patron_campo, txt, perl = TRUE)[[1]]
                           if (m[1] == -1) return(.sin_loc())
                           list(ini = as.integer(m), largo = attr(m, "match.length"))
                         },
                         valor_de = function(campo) {
                           clave <- normalizar_nombre(sub(.patron_campo, "\\1", campo, perl = TRUE))
                           if (clave %in% preserve_unassigned) return(campo)
                           if (!is.null(qr[[clave]])) return(paste0("@@CHQR", qr[[clave]], "@@"))
                           if (!is.null(image[[clave]])) return(paste0("@@CHIM", image[[clave]], "@@"))
                           val <- valores[[clave]]
                           if (is.null(val) || is.na(val)) "" else as.character(val)
                         })
}

editar_campos_docx <- function(plantilla, salida, renombrar = NULL, quitar = NULL, agregar = NULL) {
  ren <- if (length(renombrar)) stats::setNames(normalizar_nombre(renombrar), normalizar_nombre(names(renombrar))) else character()
  qui <- normalizar_nombre(quitar %||% character())
  if (!is.null(agregar)) {
    if (!nzchar(agregar$buscar %||% "") || !nzchar(normalizar_nombre(agregar$campo %||% "")))
      stop("To add a field give the Word text and the field name.", call. = FALSE)
    nuevo_campo <- paste0("{{", normalizar_nombre(agregar$campo), "}}")
  }
  tmp <- tempfile("chasqui_"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE))
  zip::unzip(plantilla, exdir = tmp)
  cambios <- 0L
  clave_de <- function(campo) normalizar_nombre(sub(.patron_campo, "\\1", campo, perl = TRUE))
  loc_campos <- function(txt, claves) {
    if (!grepl("{{", txt, fixed = TRUE)) return(.sin_loc())
    m <- gregexpr(.patron_campo, txt, perl = TRUE)[[1]]
    if (m[1] == -1) return(.sin_loc())
    ini <- as.integer(m); largo <- attr(m, "match.length")
    ok <- vapply(seq_along(ini), function(k) clave_de(substr(txt, ini[k], ini[k] + largo[k] - 1)) %in% claves, logical(1))
    list(ini = ini[ok], largo = largo[ok])
  }
  for (f in .partes_texto(tmp)) {
    xml <- xml2::read_xml(f)
    for (p in xml2::xml_find_all(xml, "//w:p", .ns_w)) {
      if (length(ren)) cambios <- cambios + .reemplazar_en_parrafo(p, function(t) loc_campos(t, names(ren)),
                                                                   function(campo) paste0("{{", ren[[clave_de(campo)]], "}}"))
      if (length(qui)) cambios <- cambios + .reemplazar_en_parrafo(p, function(t) loc_campos(t, qui), function(campo) "")
      if (!is.null(agregar)) cambios <- cambios + .reemplazar_en_parrafo(p,
                                                                         function(t) { m <- gregexpr(agregar$buscar, t, fixed = TRUE)[[1]]
                                                                         if (m[1] == -1) .sin_loc() else list(ini = as.integer(m), largo = attr(m, "match.length")) },
                                                                         function(campo) nuevo_campo)
    }
    xml2::write_xml(xml, f)
  }
  dir.create(dirname(salida), showWarnings = FALSE, recursive = TRUE)
  salida <- file.path(normalizePath(dirname(salida), mustWork = TRUE), basename(salida))
  if (file.exists(salida)) file.remove(salida)
  archivos <- list.files(tmp, recursive = TRUE, all.files = TRUE, include.dirs = FALSE)
  archivos <- c("[Content_Types].xml", setdiff(archivos, "[Content_Types].xml"))
  zip::zip(salida, files = archivos, root = tmp, mode = "mirror")
  list(salida = salida, cambios = as.integer(cambios))
}

# QR drawing and relationship helpers live in R/word_qr.R.
# This keeps the Word text replacement independent of image placement.

rellenar_docx <- function(plantilla, valores, salida, qr_tam_cm = 3,
                          qr_fondo = "white", qr_color = "#000000",
                          qr_borde = "match", render_as = NULL,
                          image_fit = "fit", image_width_cm = 5,
                          image_height_cm = NULL, image_options = NULL,
                          image_cache_dir = NULL, allow_local_images = TRUE,
                          preserve_unassigned = character()) {
  preserve_unassigned <- normalizar_nombre(preserve_unassigned)
  image_fit <- match.arg(image_fit, c("fit", "fill"))
  image_width_cm <- .validar_dim_word(image_width_cm, "image_width_cm")
  if (!is.null(image_height_cm))
    image_height_cm <- .validar_dim_word(image_height_cm, "image_height_cm")
  qr_fondo <- match.arg(qr_fondo, c("white", "transparent"))
  qr_borde <- match.arg(qr_borde, c("match", "template", "none"))
  if (length(qr_color) != 1L || is.na(qr_color) ||
      !is.character(qr_color) || !grepl("^#[[:xdigit:]]{6}$", qr_color)) {
    stop("QR color must be a six-digit hex value such as #000000.", call. = FALSE)
  }
  # Protect scan contrast on the standard white QR background.
  canales <- as.numeric(grDevices::col2rgb(qr_color)[, 1L]) / 255
  lineales <- ifelse(canales <= 0.04045, canales / 12.92,
                     ((canales + 0.055) / 1.055)^2.4)
  luminancia <- sum(lineales * c(0.2126, 0.7152, 0.0722))
  if (identical(qr_fondo, "white") && 1.05 / (luminancia + 0.05) < 4.5) {
    stop("QR color has insufficient contrast against a white background.", call. = FALSE)
  }
  if (!is.numeric(qr_tam_cm) || length(qr_tam_cm) != 1L ||
      is.na(qr_tam_cm) || !is.finite(qr_tam_cm) || qr_tam_cm <= 0) {
    stop("'qr_tam_cm' must be a positive number.", call. = FALSE)
  }
  if (!file.exists(plantilla)) stop("Template not found: ", plantilla, call. = FALSE)
  imagen_refs <- attr(valores, "chasqui_image_refs")
  valores <- as.list(valores)
  names(valores) <- normalizar_nombre(names(valores))
  if (!is.null(imagen_refs)) attr(valores, "chasqui_image_refs") <- imagen_refs
  campos_docx <- campos_plantilla(plantilla)
  tipos <- .tipos_render_campos(unique(c(names(valores), campos_docx)), render_as)
  campos_imagen <- intersect(campos_docx, names(tipos)[tipos == "image"])
  campos_qr <- names(tipos)[tipos == "qr"]
  tmp <- tempfile("chasqui_")
  dir.create(tmp)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  zip::unzip(plantilla, exdir = tmp)

  # Generate each distinct QR field only once for this document.
  qr <- .preparar_imagenes_qr(tmp, valores, fondo = qr_fondo, color = qr_color,
                             campos_qr = campos_qr)
  if (length(campos_imagen)) {
    propia <- is.null(image_cache_dir)
    if (propia) {
      image_cache_dir <- crear_cache_imagenes()
      on.exit(limpiar_cache_imagenes(image_cache_dir), add = TRUE)
    } else .comprobar_cache_imagenes(image_cache_dir)
    imagenes <- .preparar_imagenes_word(valores, campos_imagen, image_cache_dir, allow_local_images)
    image_state <- new.env(parent = emptyenv())
    image_state$dir <- tmp
    image_state$imagenes <- imagenes
    image_state$options <- image_options
    image_state$fit <- image_fit
    image_state$width_cm <- image_width_cm
    image_state$max_height_cm <- image_height_cm
    image_state$page <- .limites_pagina_word(tmp)
    image_state$dimensions <- lapply(imagenes, function(ruta)
      .dimensionar_imagen(ruta, .tipo_imagen_firma(ruta)))
    image_state$numero <- 0L
    image_markers <- .nuevos_marcadores_imagen(imagenes)
  } else {
    image_state <- NULL
    image_markers <- list()
  }
  usados <- integer()
  valores_proceso <- valores
  valores_proceso[c(campos_qr, campos_imagen)] <- ""
  partes <- .partes_texto(tmp)

  for (f in partes) {
    xml <- xml2::read_xml(f)
    # A relationship Id belongs to a DOCX part, never to the whole ZIP.
    relaciones <- .ids_relaciones_qr(tmp, f, qr)
    for (p in xml2::xml_find_all(xml, "//w:p", .ns_w)) {
      .reemplazar_parrafo(p, valores_proceso, .qr_indices(qr), image_markers,
                           preserve_unassigned = preserve_unassigned)
    }

    # Drawn Word shapes use the shape dimensions. Other placeholders retain
    # the traditional inline insertion controlled by qr_tam_cm.
    contador <- .contador_dibujos(xml)
    dibujos <- .insertar_qr_formas(xml, relaciones, contador, fondo = qr_fondo,
                                   borde = qr_borde)
    inline <- .insertar_qr_inline(xml, relaciones,
                                 round(qr_tam_cm * 360000), contador)
    if (!is.null(image_state)) {
      .insertar_imagenes_formas(xml, image_state, f)
      .insertar_imagenes_inline(xml, image_state, f, contador = contador)
    }
    indices <- unique(c(dibujos, inline))
    if (length(indices)) {
      .registrar_qr_parte(tmp, f, qr, relaciones, indices)
      usados <- unique(c(usados, indices))
    }
    xml2::write_xml(xml, f)
  }

  # QR values without any placeholder do not become unused media files.
  todos <- seq_along(qr)
  for (i in setdiff(todos, usados)) {
    unlink(file.path(tmp, "word", "media", qr[[i]]$archivo))
  }
  if (length(usados) || (!is.null(image_state) && image_state$numero > 0L))
    .registrar_tipo_png(tmp)

  dir.create(dirname(salida), showWarnings = FALSE, recursive = TRUE)
  salida <- file.path(normalizePath(dirname(salida), mustWork = TRUE), basename(salida))
  if (file.exists(salida)) file.remove(salida)
  archivos <- list.files(tmp, recursive = TRUE, all.files = TRUE, include.dirs = FALSE)
  archivos <- c("[Content_Types].xml", setdiff(archivos, "[Content_Types].xml"))
  zip::zip(salida, files = archivos, root = tmp, mode = "mirror")
  invisible(salida)
}

buscar_soffice <- function() {
  op <- getOption("chasqui.soffice")
  if (is.character(op) && length(op) == 1L && !is.na(op) && nzchar(op)) {
    # Do not enable PDF controls for an invalid custom executable path.
    if (file.exists(op)) return(normalizePath(op, mustWork = TRUE))
    found <- Sys.which(op)
    if (nzchar(found)) return(unname(found))
  }
  r <- Sys.which(c("soffice", "libreoffice"))
  r <- r[nzchar(r)]
  if (length(r)) return(unname(r[1]))
  cand <- c("C:/Program Files/LibreOffice/program/soffice.exe",
            "C:/Program Files (x86)/LibreOffice/program/soffice.exe",
            "/Applications/LibreOffice.app/Contents/MacOS/soffice")
  cand <- cand[file.exists(cand)]
  if (length(cand)) cand[1] else ""
}

.soffice_convertir <- function(archivos, dir_salida, formato) {
  so <- buscar_soffice()
  if (!nzchar(so)) stop("To do this install LibreOffice (free): https://www.libreoffice.org", call. = FALSE)
  dir.create(dir_salida, showWarnings = FALSE, recursive = TRUE)
  perfil <- tempfile("lo_perfil_"); dir.create(perfil)
  on.exit(unlink(perfil, recursive = TRUE), add = TRUE)
  uri <- paste0("file://", if (.Platform$OS.type == "windows") "/" else "", gsub("\\\\", "/", normalizePath(perfil)))
  args <- c("--headless", paste0("-env:UserInstallation=", uri), "--convert-to", formato,
            "--outdir", shQuote(normalizePath(dir_salida)), shQuote(normalizePath(archivos)))
  env <- if (.Platform$OS.type == "windows") character() else c("LD_LIBRARY_PATH=", "DYLD_LIBRARY_PATH=")
  res <- tryCatch(system2(so, args, stdout = TRUE, stderr = TRUE, env = env),
                  error = function(e) structure(conditionMessage(e), status = 1L))
  salidas <- file.path(dir_salida, paste0(tools::file_path_sans_ext(basename(archivos)), ".", formato))
  list(salidas = salidas[file.exists(salidas)], log = res)
}

docx_a_pdf <- function(archivos, dir_salida = dirname(archivos[1])) {
  r <- .soffice_convertir(archivos, dir_salida, "pdf")
  if (!length(r$salidas)) warning("LibreOffice could not create the PDFs: ", paste(utils::tail(r$log, 3), collapse = " "), call. = FALSE)
  r$salidas
}

docx_a_png <- function(archivo, dir_salida = dirname(archivo)) {
  .soffice_convertir(archivo, dir_salida, "png")$salidas
}

parrafos_docx <- function(plantilla) {
  if (!file.exists(plantilla)) stop("Template not found: ", plantilla, call. = FALSE)
  tmp <- tempfile("chasqui_"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE))
  zip::unzip(plantilla, exdir = tmp)
  .texto_parrafos(xml2::read_xml(file.path(tmp, "word", "document.xml")))
}

# Schematic quick view: only top-level Word paragraphs, with nested textboxes
# flattened into their anchoring paragraph. Modern Choice and legacy Fallback
# are alternative representations, not extra document paragraphs.
.parrafos_vista_rapida_word <- function(plantilla) {
  if (!file.exists(plantilla)) stop("Template not found: ", plantilla, call. = FALSE)
  carpeta <- tempfile("chasqui_quick_word_")
  dir.create(carpeta)
  on.exit(unlink(carpeta, recursive = TRUE), add = TRUE)
  zip::unzip(plantilla, exdir = carpeta)
  xml <- .seleccionar_ramas_word(xml2::read_xml(
    file.path(carpeta, "word", "document.xml")))
  ps <- xml2::xml_find_all(xml,
    "//w:body//w:p[not(ancestor::w:txbxContent) and not(ancestor::v:textbox)]",
    .ns_qr)
  vapply(ps, function(p) paste(xml2::xml_text(
    xml2::xml_find_all(p, ".//w:t", .ns_qr)), collapse = ""),
    character(1), USE.NAMES = FALSE)
}

vista_html_docx <- function(plantilla, valores, render_as = NULL,
                            image_options = NULL,
                            preserve_unassigned = character()) {
  preserve_unassigned <- normalizar_nombre(preserve_unassigned)
  valores <- as.list(valores); names(valores) <- normalizar_nombre(names(valores))
  # A quick preview must classify every placeholder in the Word template,
  # including fields absent from the selected row or mapping. Looking up an
  # absent key with tipos[[clave]] otherwise raises subscriptOutOfBoundsError.
  parrafos <- .parrafos_vista_rapida_word(plantilla)
  tipos <- .tipos_render_campos(
    unique(c(names(valores), campos_en_texto(parrafos))), render_as)
  esc <- function(x) { x <- gsub("&", "&amp;", x, fixed = TRUE); x <- gsub("<", "&lt;", x, fixed = TRUE); gsub(">", "&gt;", x, fixed = TRUE) }
  una <- function(p) {
    m <- gregexpr(.patron_campo, p, perl = TRUE)[[1]]
    if (m[1] == -1) return(esc(p))
    largos <- attr(m, "match.length"); out <- character(); pos <- 1
    for (k in seq_along(m)) {
      if (m[k] > pos) out <- c(out, esc(substr(p, pos, m[k] - 1)))
      campo <- substr(p, m[k], m[k] + largos[k] - 1)
      clave <- normalizar_nombre(sub(.patron_campo, "\\1", campo, perl = TRUE))
      val <- valores[[clave]]; val <- if (is.null(val) || is.na(val)) "" else as.character(val)
      # No image source URL may be revealed in the quick HTML preview.
      op <- if (is.list(image_options)) image_options[[clave]] else NULL
      etiqueta_imagen <- "[Image]"
      if (is.list(op)) {
        detalles <- character()
        if (is.character(op$fit) && length(op$fit) == 1L &&
            !is.na(op$fit) && op$fit %in% c("fit", "fill"))
          detalles <- c(detalles, paste0("Shape: ", tools::toTitleCase(op$fit)))
        if (is.numeric(op$width_cm) && length(op$width_cm) == 1L &&
            is.finite(op$width_cm))
          detalles <- c(detalles, paste0("Outside shape: ",
                         format(op$width_cm, trim = TRUE), " cm"))
        if (length(detalles)) etiqueta_imagen <- paste0(
          "[Image - ", paste(detalles, collapse = " / "), "]")
      }
      out <- c(out, if (clave %in% preserve_unassigned)
                 paste0('<mark class="vacio">', esc(campo), '</mark>')
               else if (identical(tipos[[clave]], "image"))
                 paste0('<mark class="image">', esc(etiqueta_imagen), '</mark>')
               else if (nzchar(val) && identical(tipos[[clave]], "qr")) sprintf("<mark class=\"qr\">&#9638; QR: %s</mark>", esc(val))
               else if (nzchar(val)) sprintf("<mark>%s</mark>", gsub("\n", "<br>", esc(val), fixed = TRUE))
               else sprintf("<mark class=\"vacio\">[%s]</mark>", esc(clave)))
      pos <- m[k] + largos[k]
    }
    if (pos <= nchar(p)) out <- c(out, esc(substr(p, pos, nchar(p))))
    paste(out, collapse = "")
  }
  cuerpo <- vapply(parrafos, function(p)
    if (!nzchar(trimws(p))) "<p>&nbsp;</p>" else paste0("<p>", una(p), "</p>"), character(1), USE.NAMES = FALSE)
  paste0("<div class=\"hoja\">", paste(cuerpo, collapse = "\n"), "</div>")
}

vista_previa_docx <- function(plantilla, valores, qr_tam_cm = 3,
                              qr_fondo = "white", qr_color = "#000000",
                              qr_borde = "match", render_as = NULL,
                              image_fit = "fit", image_width_cm = 5,
                              image_height_cm = NULL, image_options = NULL,
                              image_cache_dir = NULL, allow_local_images = TRUE) {
  d <- tempfile("chasqui_vista_"); dir.create(d)
  f <- rellenar_docx(plantilla, valores, file.path(d, "vista.docx"), qr_tam_cm = qr_tam_cm,
                     qr_fondo = qr_fondo, qr_color = qr_color, qr_borde = qr_borde,
                     render_as = render_as, image_fit = image_fit,
                     image_width_cm = image_width_cm,
                     image_height_cm = image_height_cm,
                     image_options = image_options,
                     image_cache_dir = image_cache_dir,
                     allow_local_images = allow_local_images)
  docx_a_png(f, d)
}