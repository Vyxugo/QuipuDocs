# Generate downloadable document batches


observeEvent(list(rv$datos, rv$plantilla, rv$campos_word, rv$elementos,
                  field_mapping(), field_render_types(), field_image_options(),
                  input$tipo, input$formatos, input$nombre_zip, input$prueba,
                  input$certificado_dpi, input$qr_cm, input$qr_fondo,
                  input$qr_color, input$qr_borde), {
  if (identical(rv$tipo, "imagen") &&
      !is.null(rv$resultado$certificate_snapshot)) {
    current <- rv$resultado
    if (!isTRUE(current$stale)) {
      current$stale <- TRUE
      rv$resultado <- current
    }
    return()
  }
  rv$resultado <- NULL
}, ignoreInit = TRUE)

.qp_package_name <- function(name, mode = "word") {
  if (!is.character(name) || length(name) != 1L || is.na(name)) name <- ""
  name <- sub("[.]zip$", "", trimws(name), ignore.case = TRUE)
  name <- gsub("[^[:alnum:]_. -]+", "_", name)
  name <- gsub("[[:cntrl:]]+", "", name)
  name <- trimws(sub("[. ]+$", "", substr(name, 1L, 80L)))
  if (!nzchar(name) || name %in% c(".", ".."))
    name <- if (identical(mode, "imagen")) "Quipu_Certificates" else "Quipu_Word"
  paste0(name, ".zip")
}

observeEvent(input$generar, {
  if (!template_matches_export())
    return(notify_user(t("ui.generation.choose_template")))
  formats <- selected_export_formats()
  if (!length(formats))
    return(notify_user(t("ui.generation.choose_format")))
  dpi <- if (identical(export_mode(), "imagen"))
    tryCatch(QuipuDocs:::.validate_certificate_dpi(input$certificado_dpi),
             error = identity) else 300L
  if (inherits(dpi, "error")) return(notify_user(dpi))
  test <- isTRUE(input$prueba)
  snapshot <- if (identical(export_mode(), "imagen"))
    isolate(studio_export_snapshot()) else NULL
  if (!identical(snapshot$purpose, "generate")) snapshot <- NULL
  data <- tryCatch(if (!is.null(snapshot)) {
    if (test) snapshot$sample else snapshot$data
  } else mapped_data(if (test && !is.null(rv$datos)) 1L else NULL),
    error = identity)
  design <- if (!is.null(snapshot)) snapshot$elements else rv$elementos
  template <- if (!is.null(snapshot)) snapshot$template else rv$plantilla
  if (inherits(data, "error")) return(notify_user(data))
  output_dir <- tempfile("quipu_output_")
  register_temporary_file(c(output_dir, paste0(output_dir, ".zip")))
  result <- withProgress(message = t("ui.generation.progress"), value = 0, {
    tryCatch(generate_batch(
      data, template, output_dir = output_dir, formats = formats,
      elements = design,
      row_indices = if (test && !is.null(rv$datos)) 1L else NULL,
      progress = function(i, n) incProgress(1 / max(1, n)),
      compress = TRUE, qr_size_cm = input$qr_cm %||% 3,
      qr_background = input$qr_fondo %||% "white",
      qr_color = input$qr_color %||% "#000000",
      qr_border = input$qr_borde %||% "match",
      render_as = field_render_types(),
      image_options = field_image_options(),
      image_cache_dir = if (any(field_render_types() == "image") ||
        (identical(rv$tipo, "imagen") && any(vapply(design,
          function(element) identical(element$type, "image"), logical(1)))))
        get_image_cache() else NULL,
      allow_local_images = FALSE, pdf_engine = "dxpdf", dpi = dpi,
      language = current_language()), error = identity)
  })
  if (inherits(result, "error")) return(notify_user(result))
  result$download_name <- .qp_package_name(input$nombre_zip %||% "", export_mode())
  if (!is.null(snapshot)) result$certificate_snapshot <- design
  rv$resultado <- result
})

output$qp_zip_ready <- reactive({
  result <- rv$resultado
  !is.null(result) && !is.null(result$zip) && length(result$zip) == 1L &&
    file.exists(result$zip) && isTRUE(file.info(result$zip)$size > 0)
})
outputOptions(output, "qp_zip_ready", suspendWhenHidden = FALSE)

output$qp_export_result <- renderUI({
  result <- rv$resultado
  if (is.null(result)) return(NULL)
  generated <- result$files[file.exists(result$files)]
  count <- length(unique(tools::file_path_sans_ext(basename(generated))))
  failures <- nrow(result$errors)
  warnings <- length(result$warnings)
  complete <- failures == 0L && warnings == 0L && length(generated) > 0L
  div(class = if (complete) "qp-export-feedback is-success"
      else "qp-export-feedback is-warning",
    div(class = "qp-export-feedback-line",
      quipu_icon(if (complete) "circle-check" else "triangle-alert"),
      tags$span(if (complete) t("ui.generation.success", count)
                else t("ui.generation.partial", count, failures, warnings))),
    if (!is.null(result$zip) && file.exists(result$zip))
      div(class = "qp-export-file", quipu_icon("file-text"),
        tags$span(result$download_name)),
    if (!is.null(result$certificate_snapshot) &&
        (isTRUE(result$stale) ||
          !identical(result$certificate_snapshot, rv$elementos)))
      tags$p(class = "text-muted small", t("ui.generation.previous_snapshot")),
    if (failures || warnings) tags$details(class = "qp-export-errors",
      tags$summary(t("ui.generation.details")),
      if (warnings) tags$ul(lapply(seq_along(result$warnings), function(index) {
        key <- result$warning_keys[[index]]
        params <- result$warning_parameters[[index]] %||% list()
        text <- tryCatch(do.call(QuipuDocs::translate_quipu,
          c(list(key = key, language = current_language()), params)),
          error = function(error) t("errors.unexpected"))
        tags$li(text)
      })),
      if (failures) tags$ul(lapply(seq_len(failures), function(index) {
        key <- result$errors$error_key[[index]]
        params <- result$errors$error_parameters[[index]] %||% list()
        message <- tryCatch(do.call(QuipuDocs::translate_quipu,
          c(list(key = key, language = current_language()), params)),
          error = function(error) t("errors.unexpected"))
        tags$li(t("ui.generation.row_error", result$errors$row[[index]], message))
      })))
  )
})

output$dl_zip <- downloadHandler(
  filename = function() {
    result <- rv$resultado
    if (is.null(result)) return(.qp_package_name("", export_mode()))
    result$download_name %||% .qp_package_name("", export_mode())
  },
  content = function(file) {
    result <- rv$resultado
    if (is.null(result) || is.null(result$zip) || !file.exists(result$zip) ||
        !isTRUE(file.info(result$zip)$size > 0))
      QuipuDocs::abort_quipu("errors.shiny_zip_not_ready")
    if (!isTRUE(file.copy(result$zip, file, overwrite = TRUE)))
      QuipuDocs::abort_quipu("errors.shiny_zip_copy_failed")
  })
