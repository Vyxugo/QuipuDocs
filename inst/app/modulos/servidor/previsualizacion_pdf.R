# Previsualización de plantillas DOCX en PDF

preview_row_label <- reactive({
  S(rv$plantilla)
  if (is.null(rv$datos)) "No data table: using manual values."
  else paste0("/ ", nrow(rv$datos))
})
output$pie_vista <- renderText(preview_row_label())
output$pie_vista_word <- renderText(paste0("/ ", if (is.null(rv$datos)) 1L else nrow(rv$datos)))

# Generate a DOCX for one row, then render that file to a session-private PDF.
# Reuse the result when nothing has changed; batch generation stays separate.
vista_args <- debounce(reactive(list(
  tpl = rv$plantilla, v = valores_vista(), qr = input$qr_cm %||% 3,
  fondo = input$qr_fondo %||% "white", color = input$qr_color %||% "#000000",
  borde = input$qr_borde %||% "match", render_as = render_as_campos(),
  image_options = image_options_campos(), unassigned = campos_preview_libres()
)), 700)
observe({
  S(identical(rv$tipo, "word"), rv$plantilla)
  req(nzchar(pdf_engine()))
  a <- vista_args()
  tipo <- a$render_as
  tipo[names(tipo) %in% a$unassigned] <- "text"
  a$render_as <- tipo

  # Re-send the same URL when switching back from Certificate; JS will
  # avoid reloading an already mounted iframe with unchanged content.
  cached <- identical(preview_files$args, a) && !is.null(preview_files$pdf) &&
    file.exists(preview_files$pdf)
  revision <- preview_files$revision + if (cached) 0L else 1L
  # Every attempt needs a fresh DOCX path. An interrupted PDF conversion may
  # leave a DOCX locked on Windows; a failed attempt must not reuse its name.
  candidate <- tempfile(paste0("document-", revision, "-"),
                        tmpdir = preview_dir, fileext = ".docx")
  candidate_pdf <- file.path(preview_dir, paste0(
    tools::file_path_sans_ext(basename(candidate)), ".pdf"))
  msg <- if (cached) {
    list(mode = "pdf", url = paste0(preview_pdf_url,
      if (grepl("?", preview_pdf_url, fixed = TRUE)) "&" else "?", "rev=", revision))
  } else tryCatch({
    rellenar_docx(a$tpl, a$v, candidate, qr_tam_cm = a$qr,
      qr_fondo = a$fondo, qr_color = a$color, qr_borde = a$borde,
      render_as = a$render_as, image_options = a$image_options,
      image_cache_dir = if (any(a$render_as == "image")) obtener_cache_imagenes() else NULL,
      allow_local_images = FALSE, preserve_unassigned = a$unassigned)
    # Compatibilidad de figuras con PDF: solo modifica este DOCX temporal.
    quipu:::.preparar_docx_pdf_figuras(candidate)
    pdf <- suppressWarnings(docx_a_pdf(candidate, preview_dir,
      motor = "dxpdf"))
    if (length(pdf) != 1L || !file.exists(pdf) ||
        !isTRUE(file.info(pdf)$size > 0))
      stop("The selected PDF engine did not produce a valid preview.")

    # Publish only a complete PDF; the previous document remains visible
    # until the native viewer switches to the new revision.
    previous <- c(preview_files$docx, preview_files$pdf)
    preview_files$docx <- candidate
    preview_files$pdf <- pdf[[1L]]
    preview_files$args <- a
    preview_files$revision <- revision
    preview_files$old_files <- c(preview_files$old_files, previous)
    if (length(preview_files$old_files) > 4L) {
      unlink(utils::head(preview_files$old_files, -4L))
      preview_files$old_files <- utils::tail(preview_files$old_files, 4L)
    }
    uri <- paste0(preview_pdf_url,
                  if (grepl("?", preview_pdf_url, fixed = TRUE)) "&" else "?",
                  "rev=", revision)
    list(mode = "pdf", url = uri)
  }, error = function(e) {
    # A failed Word conversion may still hold the DOCX open on Windows.
    # Cleanup is best effort; the session directory is also removed on exit.
    suppressWarnings(unlink(c(candidate, candidate_pdf)))
    list(error = conditionMessage(e))
  })
  session$onFlushed(function() {
    if (!is.null(msg$error))
      session$sendCustomMessage("chasqui_preview_error", msg)
    else session$sendCustomMessage("chasqui_preview_load", msg)
  }, once = TRUE)
})
