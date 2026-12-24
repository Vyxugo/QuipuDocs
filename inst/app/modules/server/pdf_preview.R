# Create and publish the private Word PDF preview

preview_row_label <- reactive({
  S(rv$plantilla)
  if (is.null(rv$datos)) t("ui.pdf.manual_values")
  else paste0("/ ", nrow(rv$datos))
})
output$pie_vista <- renderText(preview_row_label())
output$pie_vista_word <- renderText(paste0("/ ", if (is.null(rv$datos)) 1L else nrow(rv$datos)))

# Generate a DOCX for one row, then render that file to a session-private PDF.
# Reuse the result when nothing has changed; batch generation stays separate.
word_preview_args <- debounce(reactive(list(
  tpl = rv$plantilla, v = preview_values(), qr = input$qr_cm %||% 3,
  fondo = input$qr_fondo %||% "white", color = input$qr_color %||% "#000000",
  borde = input$qr_borde %||% "match", render_as = field_render_types(),
  image_options = field_image_options(), unassigned = unassigned_preview_fields()
)), 700)
# Page view for computers and online versions without a PDF converter.
output$quipu_word_pages <- renderUI({
  if (is.null(rv$plantilla))
    return(div(class = "qp-pdf-empty", t("ui.pdf.empty")))
  S(identical(rv$tipo, "word"), !nzchar(pdf_engine()))
  a <- word_preview_args()
  a$render_as[names(a$render_as) %in% a$unassigned] <- "text"
  document <- tempfile("pages-", tmpdir = preview_dir, fileext = ".docx")
  page <- sub("docx$", "html", document)
  on.exit(unlink(c(document, page)))
  html <- tryCatch({
    fill_docx_template(a$tpl, a$v, document, qr_size_cm = a$qr,
      qr_background = a$fondo, qr_color = a$color, qr_border = a$borde,
      render_as = a$render_as, image_options = a$image_options,
      image_cache_dir = if (any(a$render_as == "image")) get_image_cache() else NULL,
      allow_local_images = FALSE, preserve_unassigned = a$unassigned)
    QuipuDocs:::.ms_preview_html(document, page, labels = c(
      picture = t("ui.manuscript.preview_picture"),
      note = t("ui.manuscript.preview_note"),
      print = t("ui.manuscript.save_pdf")))
    QuipuDocs:::.ms_read_text(page)
  }, error = identity)
  if (inherits(html, "error"))
    return(div(class = "qp-data-error", role = "alert", localize_error(html)))
  tags$iframe(class = "qp-ms-preview qp-word-pages",
    sandbox = "allow-scripts allow-modals", title = t("ui.pdf.docx_preview"),
    srcdoc = html)
})

observe({
  S(identical(rv$tipo, "word"), rv$plantilla)
  req(nzchar(pdf_engine()))
  a <- word_preview_args()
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
  operation <- "document"
  msg <- if (cached) {
    list(mode = "pdf", url = paste0(preview_pdf_url,
      if (grepl("?", preview_pdf_url, fixed = TRUE)) "&" else "?", "rev=", revision))
  } else tryCatch({
    fill_docx_template(a$tpl, a$v, candidate, qr_size_cm = a$qr,
      qr_background = a$fondo, qr_color = a$color, qr_border = a$borde,
      render_as = a$render_as, image_options = a$image_options,
      image_cache_dir = if (any(a$render_as == "image")) get_image_cache() else NULL,
      allow_local_images = FALSE, preserve_unassigned = a$unassigned)
    operation <- "conversion"
    QuipuDocs:::.prepare_docx_pdf_shapes(candidate)
    converted <- QuipuDocs:::.convert_docx_with_dxpdf(
      candidate, preview_dir,
      timeout_seconds = max(30, getOption("quipu.dxpdf_timeout", 15)))
    pdf <- converted$outputs
    if (length(converted$log))
      message("Quipu Word preview conversion: ", converted$log[[1L]])
    if (length(pdf) != 1L || !file.exists(pdf) ||
        !isTRUE(file.info(pdf)$size > 0))
      QuipuDocs::abort_quipu("errors.shiny_pdf_preview_failed")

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
    message("Quipu Word preview (", operation, "): ", conditionMessage(e))
    # A failed Word conversion may still hold the DOCX open on Windows.
    # Cleanup is best effort; the session directory is also removed on exit.
    suppressWarnings(unlink(c(candidate, candidate_pdf)))
    list(error = localize_error(e))
  })
  session$onFlushed(function() {
    if (!is.null(msg$error))
      session$sendCustomMessage("quipu_preview_error", msg)
    else session$sendCustomMessage("quipu_preview_load", msg)
  }, once = TRUE)
})
