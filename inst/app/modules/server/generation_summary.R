# Generation summary


document_count <- reactive({
  S(rv$plantilla)
  nrow(mapped_data())
})
output$resumen_gen <- renderUI({
  if (is.null(rv$plantilla)) return(NULL)
  count <- document_count()
  note <- if (identical(rv$tipo, "imagen") && !is.null(rv$datos) &&
              nrow(rv$datos) > 1L && count == 1L)
    paste0(" ", t("ui.generation.unmapped")) else ""
  text <- if (isTRUE(input$prueba) && count > 1L)
    t("ui.generation.test_mode", count)
  else t("ui.generation.count", count)
  p(class = "small", paste0(text, note))
})

# Show how the first document will be named with the current pattern.
output$qp_filename_example <- renderUI({
  if (is.null(rv$plantilla)) return(NULL)
  data <- tryCatch(mapped_data(if (is.null(rv$datos)) NULL else 1L),
                   error = function(e) NULL)
  if (is.null(data) || !nrow(data)) return(NULL)
  pattern <- .qp_filename_pattern(input$nombre_archivos) %||%
    QuipuDocs:::.batch_default_filename(data)
  example <- tryCatch(QuipuDocs:::sanitize_filename(QuipuDocs::fill_text_template(
    pattern, QuipuDocs:::get_row_values(data, 1L, 1L, current_language()))),
    error = function(e) NULL)
  if (is.null(example)) return(NULL)
  folder_field <- input$carpeta_por %||% ""
  folder_note <- NULL
  if (nzchar(folder_field)) {
    all_data <- tryCatch(mapped_data(), error = function(e) NULL)
    folders <- tryCatch(QuipuDocs:::.batch_folder_names(
      .qp_folder_pattern(folder_field), all_data, seq_len(nrow(all_data)),
      current_language()), error = function(e) NULL)
    if (length(folders)) {
      example <- paste0(folders[[1L]], "/", example)
      folder_note <- p(class = "mb-1", t("ui.generation.folder_help",
                                         folder_field, length(unique(folders))))
    }
  }
  fields <- unique(c("n", template_fields()))
  div(class = "small text-muted qp-filename-example",
      folder_note,
      p(class = "mb-1", t("ui.generation.filename_example",
                          paste0(example, ".", single_download_format()))),
      p(class = "mb-2", t("ui.generation.filename_fields",
                          paste0("{{", fields, "}}", collapse = ", "))))
})

# Offer the template fields as folder choices and keep a still-valid choice.
observe({
  fields <- template_fields()
  choices <- c(stats::setNames("", t("ui.generation.folder_none")),
               stats::setNames(fields, fields))
  current <- isolate(input$carpeta_por) %||% ""
  updateSelectInput(session, "carpeta_por", choices = choices,
                    selected = if (current %in% fields) current else "")
})
