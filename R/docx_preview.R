#' Extract text from Word paragraphs
#'
#' Returns the text of document body and table paragraphs in document order.
#'
#' @param template Existing DOCX template file.
#' @return Character vector of paragraph text.
#' @export
extract_docx_paragraphs <- function(template) {
  tmp <- tempfile("quipu_"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE))
  .unpack_docx(template, tmp)
  .extract_paragraph_text(xml2::read_xml(file.path(tmp, "word", "document.xml")))
}

# Schematic quick view: only top-level Word paragraphs, with nested textboxes
# flattened into their anchoring paragraph. Modern Choice and legacy Fallback
# are alternative representations, not extra document paragraphs.
.extract_word_preview_paragraphs <- function(template) {
  directory <- tempfile("quipu_quick_word_")
  dir.create(directory)
  on.exit(unlink(directory, recursive = TRUE), add = TRUE)
  .unpack_docx(template, directory)
  xml <- .select_word_xml_branches(xml2::read_xml(
    file.path(directory, "word", "document.xml")))
  ps <- xml2::xml_find_all(xml,
    "//w:body//w:p[not(ancestor::w:txbxContent) and not(ancestor::v:textbox)]",
    .ns_qr)
  vapply(ps, function(p) paste(xml2::xml_text(
    xml2::xml_find_all(p, ".//w:t", .ns_qr)), collapse = ""),
    character(1), USE.NAMES = FALSE)
}

#' Build a bilingual schematic HTML preview of a Word document
#'
#' Highlights substituted fields and image/QR placeholders without exposing
#' remote image URLs. It is not a layout-accurate Word rendering.
#'
#' @param template Existing DOCX template file.
#' @param values Named list of document field values.
#' @param render_as Optional named field render types.
#' @param image_options Optional named per-field image options.
#' @param preserve_unassigned Fields left as unmodified placeholders.
#' @param language UI label language: `"en"` or `"es"`.
#' @return HTML character string.
#' @export
render_docx_html_preview <- function(template, values, render_as = NULL,
                            image_options = NULL,
                            preserve_unassigned = character(), language = "en") {
  language <- .validate_quipu_language(language)
  preserve_unassigned <- normalize_field_name(preserve_unassigned)
  values <- as.list(values); names(values) <- normalize_field_name(names(values))
  # A quick preview must classify every placeholder in the Word template,
  # including fields absent from the selected row or mapping. Looking up an
  # absent key with types[[key]] otherwise raises subscriptOutOfBoundsError.
  paragraphs <- .extract_word_preview_paragraphs(template)
  types <- .resolve_field_render_types(
    unique(c(names(values), extract_text_fields(paragraphs))), render_as)
  escape_html <- function(x) { x <- gsub("&", "&amp;", x, fixed = TRUE); x <- gsub("<", "&lt;", x, fixed = TRUE); gsub(">", "&gt;", x, fixed = TRUE) }
  render_one <- function(p) {
    m <- gregexpr(.field_pattern, p, perl = TRUE)[[1]]
    if (m[1] == -1) return(escape_html(p))
    lengths <- attr(m, "match.length"); out <- character(); pos <- 1
    for (k in seq_along(m)) {
      if (m[k] > pos) out <- c(out, escape_html(substr(p, pos, m[k] - 1)))
      field <- substr(p, m[k], m[k] + lengths[k] - 1)
      key <- normalize_field_name(sub(.field_pattern, "\\1", field, perl = TRUE))
      value <- values[[key]]; value <- if (is.null(value) || length(value) != 1L || is.na(value)) "" else as.character(value)
      # No image source URL may be revealed in the quick HTML preview.
      option <- if (is.list(image_options)) image_options[[key]] else NULL
      image_label <- paste0("[", translate_quipu("preview.image", language), "]")
      if (is.list(option)) {
        details <- character()
        if (is.character(option$fit) && length(option$fit) == 1L &&
            !is.na(option$fit) && option$fit %in% c("fit", "fill"))
          details <- c(details, paste0(translate_quipu("preview.image_shape", language), ": ",
                            translate_quipu(paste0("preview.image_", option$fit),
                                            language)))
        if (is.numeric(option$width_cm) && length(option$width_cm) == 1L &&
            is.finite(option$width_cm))
          details <- c(details, paste0(translate_quipu("preview.image_outside", language), ": ",
                         format(option$width_cm, trim = TRUE), " cm"))
        if (length(details)) image_label <- paste0(
          "[", translate_quipu("preview.image", language), " - ",
          paste(details, collapse = " / "), "]")
      }
      out <- c(out, if (key %in% preserve_unassigned)
                 paste0('<mark class="missing">', escape_html(field), '</mark>')
               else if (identical(types[[key]], "image"))
                 paste0('<mark class="image">', escape_html(image_label), '</mark>')
               else if (nzchar(value) && identical(types[[key]], "qr")) sprintf("<mark class=\"qr\">&#9638; QR: %s</mark>", escape_html(value))
               else if (nzchar(value)) sprintf("<mark>%s</mark>", gsub("\n", "<br>", escape_html(value), fixed = TRUE))
               else sprintf("<mark class=\"vacio\">[%s]</mark>", escape_html(key)))
      pos <- m[k] + lengths[k]
    }
    if (pos <= nchar(p)) out <- c(out, escape_html(substr(p, pos, nchar(p))))
    paste(out, collapse = "")
  }
  body <- vapply(paragraphs, function(p)
    if (!nzchar(trimws(p))) "<p>&nbsp;</p>" else paste0("<p>", render_one(p), "</p>"), character(1), USE.NAMES = FALSE)
  paste0("<div class=\"quipu-page\">", paste(body, collapse = "\n"), "</div>")
}

#' Render a Word document preview as PNG
#'
#' Fills a temporary DOCX using Quipu and converts its first page to PNG.
#' PDF pagination may differ from Microsoft Word. The caller is responsible
#' for cleaning up the returned temporary file and its directory.
#'
#' @param template Existing DOCX template.
#' @param values Named list of document field values.
#' @param qr_size_cm Default inline QR side length in centimeters.
#' @param qr_background QR background: `"white"` or `"transparent"`.
#' @param qr_color QR foreground color.
#' @param qr_border QR outline handling mode.
#' @param render_as Optional named field render types.
#' @param image_fit Default `"fit"` or `"fill"`.
#' @param image_width_cm Default inline width in centimeters.
#' @param image_height_cm Optional maximum inline image height.
#' @param image_options Optional per-field image options.
#' @param image_cache_dir Optional Quipu private image cache.
#' @param allow_local_images Allow local image files in direct R calls.
#' @return Path to the generated temporary PNG.
#' @export
create_docx_preview <- function(template, values, qr_size_cm = 3,
                              qr_background = "white", qr_color = "#000000",
                              qr_border = "match", render_as = NULL,
                              image_fit = "fit", image_width_cm = 5,
                              image_height_cm = NULL, image_options = NULL,
                              image_cache_dir = NULL, allow_local_images = TRUE) {
  d <- tempfile("quipu_preview_")
  dir.create(d)
  f <- fill_docx_template(template, values, file.path(d, "preview.docx"), qr_size_cm = qr_size_cm,
                     qr_background = qr_background, qr_color = qr_color, qr_border = qr_border,
                     render_as = render_as, image_fit = image_fit,
                     image_width_cm = image_width_cm,
                     image_height_cm = image_height_cm,
                     image_options = image_options,
                     image_cache_dir = image_cache_dir,
                     allow_local_images = allow_local_images)
  convert_docx_to_png(f, d)
}
