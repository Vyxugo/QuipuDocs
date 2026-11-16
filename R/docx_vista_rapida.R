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