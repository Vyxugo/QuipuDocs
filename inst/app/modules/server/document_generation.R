# Generate downloadable document batches


observeEvent(list(rv$datos, rv$plantilla, rv$campos_word, rv$elementos,
                  field_mapping(), field_render_types(), field_image_options(),
                  input$tipo, input$formatos, input$nombre_zip,
                  input$nombre_archivos, input$carpeta_por, input$prueba,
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

# Keep a frozen, confirmed export snapshot while the user reviews any layout
# warnings. The modal never exports a newer/older design by accident.
qp_layout_pending <- reactiveVal(NULL)

# Return the per-document file name pattern, or NULL for the automatic name.
.qp_filename_pattern <- function(value) {
  if (!is.character(value) || length(value) != 1L || is.na(value)) return(NULL)
  value <- trimws(value)
  if (nzchar(value)) value else NULL
}

# Return a `{{field}}` folder pattern for the chosen field, or NULL.
.qp_folder_pattern <- function(field) {
  if (!is.character(field) || length(field) != 1L || is.na(field) ||
      !nzchar(field)) return(NULL)
  paste0("{{", field, "}}")
}

.qp_execute_export <- function(request) {
  output_dir <- tempfile("quipu_output_")
  register_temporary_file(c(output_dir, paste0(output_dir, ".zip")))
  result <- withProgress(message = t("ui.generation.progress"), value = 0, {
    tryCatch(generate_batch(
      request$data, request$template, output_dir = output_dir,
      formats = request$formats, elements = request$design,
      filename_pattern = request$filename_pattern,
      folder_pattern = request$folder_pattern,
      row_indices = request$row_indices,
      progress = function(i, n) incProgress(1 / max(1, n)),
      compress = TRUE, qr_size_cm = request$qr_cm,
      qr_background = request$qr_background, qr_color = request$qr_color,
      qr_border = request$qr_border,
      render_as = request$render_as,
      image_options = request$image_options,
      image_cache_dir = request$image_cache_dir,
      allow_local_images = FALSE, pdf_engine = "dxpdf", dpi = request$dpi,
      language = request$language), error = identity)
  })
  if (inherits(result, "error")) return(notify_user(result))
  result$download_name <- .qp_package_name(request$name, request$mode)
  if (isTRUE(request$confirmed_snapshot)) {
    result$certificate_snapshot <- request$design
  }
  rv$resultado <- result
}

observeEvent(input$generar, {
  qp_layout_pending(NULL)
  if (!template_matches_export())
    return(notify_user(t("ui.generation.choose_template")))
  formats <- selected_export_formats()
  if (!length(formats))
    return(notify_user(t("ui.generation.choose_format")))
  mode <- export_mode()
  dpi <- if (identical(mode, "imagen"))
    tryCatch(QuipuDocs:::.validate_certificate_dpi(input$certificado_dpi),
             error = identity) else 300L
  if (inherits(dpi, "error")) return(notify_user(dpi))
  test <- isTRUE(input$prueba)
  snapshot <- if (identical(mode, "imagen"))
    isolate(studio_export_snapshot()) else NULL
  if (!identical(snapshot$purpose, "generate")) snapshot <- NULL
  data <- tryCatch(if (!is.null(snapshot)) {
    if (test) snapshot$sample else snapshot$data
  } else mapped_data(if (test && !is.null(rv$datos)) 1L else NULL),
  error = identity)
  if (inherits(data, "error")) return(notify_user(data))
  design <- if (!is.null(snapshot)) snapshot$elements else rv$elementos
  template <- if (!is.null(snapshot)) snapshot$template else rv$plantilla
  render_types <- field_render_types()
  request <- list(data = data, template = template, design = design,
                  formats = formats, dpi = dpi, mode = mode, name = input$nombre_zip %||% "",
                  filename_pattern = .qp_filename_pattern(input$nombre_archivos),
                  folder_pattern = .qp_folder_pattern(input$carpeta_por),
                  row_indices = if (test && !is.null(rv$datos)) 1L else NULL,
                  qr_cm = input$qr_cm %||% 3,
                  qr_background = input$qr_fondo %||% "white",
                  qr_color = input$qr_color %||% "#000000",
                  qr_border = input$qr_borde %||% "match",
                  render_as = render_types,
                  image_options = field_image_options(),
                  image_cache_dir = if (any(render_types == "image") ||
                                        (identical(mode, "imagen") && any(vapply(design,
                                                                                 function(element) identical(element$type, "image"), logical(1)))))
                    get_image_cache() else NULL,
                  language = current_language(), confirmed_snapshot = !is.null(snapshot))
  if (identical(mode, "imagen")) {
    issues <- tryCatch(withProgress(
      message = t("ui.generation.layout_checking"), value = 0, {
        QuipuDocs:::.certificate_layout_issues(data, design, template,
                                               dpi = dpi, row_indices = request$row_indices %||% seq_len(nrow(data)),
                                               language = request$language,
                                               progress = function(i, n) incProgress(1 / max(1, n)))
      }), error = identity)
    if (inherits(issues, "error")) return(notify_user(issues))
    if (nrow(issues)) {
      qp_layout_pending(request)
      shown <- head(seq_len(nrow(issues)), 8L)
      showModal(modalDialog(
        title = t("ui.generation.layout_title"),
        tags$p(if (nrow(issues) == 1L)
          t("ui.generation.layout_intro_one") else
          t("ui.generation.layout_intro", nrow(issues))),
        tags$ul(style = "max-height: 45vh; overflow-y: auto; padding-right: 0.5rem;",
          lapply(shown, function(i) {
            issue <- issues[i, ]
            detail <- if (identical(issue$kind, "height")) {
              assigned <- sprintf("%.1f", issue$assigned_pct)
              needed <- sprintf("%.1f", issue$needed_pct)
              if (isTRUE(issue$line_count == 1L)) {
                t("ui.generation.layout_height_one", assigned, needed)
              } else {
                t("ui.generation.layout_height_detail", issue$line_count,
                  assigned, needed)
              }
            } else t(paste0("ui.generation.layout_", issue$kind))
            tags$li(t("ui.generation.layout_item", issue$row,
              issue$element_index, issue$field, detail))
          })),
        if (nrow(issues) > length(shown)) tags$p(
          t("ui.generation.layout_more", nrow(issues) - length(shown))),
        footer = tagList(
          actionButton("qp_layout_cancel",
                       t("ui.generation.layout_cancel")),
          actionButton("qp_layout_confirm",
                       t("ui.generation.layout_continue"), class = "btn-warning")),
        easyClose = FALSE))
      return(invisible(NULL))
    }
  }
  .qp_execute_export(request)
})

observeEvent(input$qp_layout_cancel, {
  qp_layout_pending(NULL)
  removeModal()
})

observeEvent(input$qp_layout_confirm, {
  request <- isolate(qp_layout_pending())
  if (is.null(request)) return()
  qp_layout_pending(NULL)
  removeModal()
  .qp_execute_export(request)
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
  root <- normalizePath(result$directory, winslash = "/", mustWork = FALSE)
  relative <- substring(normalizePath(generated, winslash = "/", mustWork = FALSE),
                        nchar(root) + 2L)
  count <- length(unique(tools::file_path_sans_ext(sub("^[^/]+/", "", relative))))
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
