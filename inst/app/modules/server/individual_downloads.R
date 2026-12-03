# Download a single generated document


single_download_format <- function() {
  selected <- selected_export_formats()
  if (!length(selected)) if (identical(export_mode(), "word")) "docx" else "png"
  else selected[[1L]]
}

sanitize_download_filename <- function(value) {
  sanitize_filename(as.character(value %||% "document"), max_length = 80L)
}

output$dl_uno <- downloadHandler(
  filename = function() {
    values <- base_preview_values()
    pattern <- .qp_filename_pattern(input$nombre_archivos)
    if (!is.null(pattern)) {
      named <- tryCatch(QuipuDocs::fill_text_template(pattern, values),
                        error = function(e) "")
      if (nzchar(trimws(named)))
        return(paste0(sanitize_download_filename(named), ".",
                      single_download_format()))
    }
    fields <- template_fields()
    base <- if (length(fields) && length(values[[fields[[1L]]]] %||% "") == 1L &&
                !is.na(values[[fields[[1L]]]] %||% "") &&
                nzchar(as.character(values[[fields[[1L]]]] %||% "")))
      values[[fields[[1L]]]] else "document"
    paste0(sanitize_download_filename(base), ".", single_download_format())
  },
  content = function(file) {
    if (!template_matches_export())
      QuipuDocs::abort_quipu("errors.shiny_template_missing")
    dpi <- if (identical(export_mode(), "imagen"))
      QuipuDocs:::.validate_certificate_dpi(input$certificado_dpi) else 300L
    values <- base_preview_values()
    if (!length(values)) values <- list(name = "")
    result <- generate_document(
      rv$plantilla, values, formats = single_download_format(),
      elements = rv$elementos, row_indices = selected_row(),
      qr_size_cm = input$qr_cm %||% 3,
      qr_background = input$qr_fondo %||% "white",
      qr_color = input$qr_color %||% "#000000",
      qr_border = input$qr_borde %||% "match",
      render_as = field_render_types(),
      image_options = field_image_options(),
      image_cache_dir = if (any(field_render_types() == "image") ||
        (identical(rv$tipo, "imagen") && any(vapply(rv$elementos,
          function(element) identical(element$type, "image"), logical(1)))))
        get_image_cache() else NULL,
      allow_local_images = FALSE, pdf_engine = "dxpdf",
      dpi = dpi, language = current_language())
    on.exit(unlink(result$directory, recursive = TRUE, force = TRUE), add = TRUE)
    if (!length(result$files))
      QuipuDocs::abort_quipu("errors.shiny_single_generation_failed")
    if (!isTRUE(file.copy(result$files[[1L]], file, overwrite = TRUE)))
      QuipuDocs::abort_quipu("errors.shiny_single_copy_failed")
  })
