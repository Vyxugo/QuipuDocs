# Import and export Quipu v2 mapping settings


mapped_data <- function(rows = NULL) {
  data <- rv$datos
  if (!is.null(data) && !is.null(rows))
    data <- QuipuDocs:::.filter_image_data(data, rows)
  fields <- template_fields()
  mapping <- field_mapping()
  if (identical(rv$tipo, "imagen")) {
    media_sources <- studio_media_sources()
    for (id in names(media_sources)) {
      field <- QuipuDocs:::.studio_media_field_name(id)
      source <- media_sources[[id]]
      mapping[[field]] <- if (source %in% names(rv$datos))
        list(origin = "column", value = source) else
        list(origin = "manual", value = "")
      fields <- c(fields, field)
    }
  }
  apply_field_mapping(data, fields, mapping, language = current_language())
}

apply_document_settings <- function(config) {
  if (!is.list(config) || is.null(config$mapping) ||
      is.null(config$elements)) QuipuDocs::abort_quipu("errors.mapping_invalid_config_structure")
  if (identical(rv$tipo, "imagen") && length(config$elements)) {
    rv$selected_element_id <- NULL
    rv$elementos <- QuipuDocs:::.normalize_design_elements(config$elements)
  }
  columns <- names(rv$datos)
  rv$render_import <- list()
  imported <- list()
  manual_values <- rv$studio_manuals
  for (field in intersect(names(config$mapping), template_fields())) {
    entry <- config$mapping[[field]]
    source <- if (identical(entry$origin, "column") && entry$value %in% columns)
      entry$value else if (identical(entry$origin, "today")) SOURCE_TODAY else SOURCE_MANUAL
    type <- tryCatch(if (!is.null(entry$render_as))
      normalize_render_type(entry$render_as)
    else initial_field_type(field, source), error = function(error) "text")
    rv$render_import[[field]] <- list(
      type = type, source = source,
      image_fit = entry$image_fit %||% "fit",
      image_width_cm = entry$image_width_cm %||% 5,
      preserve_shape_border = isTRUE(entry$preserve_shape_border))
    updateSelectInput(session, paste0("map_", field), selected = source)
    updateSelectInput(session, paste0("render_", field), selected = type)
    updateSelectInput(session, paste0("image_fit_", field),
                      selected = entry$image_fit %||% "fit")
    updateCheckboxInput(session, paste0("image_border_", field),
                        value = isTRUE(entry$preserve_shape_border))
    updateNumericInput(session, paste0("image_width_", field),
                       value = entry$image_width_cm %||% 5)
    if (identical(source, SOURCE_MANUAL))
      updateTextInput(session, paste0("man_", field), value = entry$value %||% "")
    imported[[field]] <- source
    if (identical(entry$origin, "manual"))
      manual_values[[field]] <- entry$value %||% ""
  }
  if (identical(rv$tipo, "imagen")) {
    rv$studio_explicit <- union(rv$studio_explicit, names(imported))
    rv$studio_latest_field <- NULL
    rv$studio_sources <- utils::modifyList(rv$studio_sources, imported)
    rv$studio_manuals <- manual_values
  }
  notify_user(t("ui.settings.loaded"), "message")
  invisible(config)
}

load_document_settings <- function(upload) {
  if (is.null(upload) || !is.data.frame(upload) || nrow(upload) != 1L)
    return(invisible(NULL))
  config <- tryCatch(read_mapping_config(upload$datapath[[1L]]),
                     error = identity)
  if (inherits(config, "error")) return(notify_user(config))
  result <- tryCatch(apply_document_settings(config), error = identity)
  if (inherits(result, "error")) notify_user(result)
  invisible(result)
}

observeEvent(input$up_config, load_document_settings(input$up_config))
observeEvent(input$studio_up_config,
             load_document_settings(input$studio_up_config))
output$dl_config <- downloadHandler(
  filename = function() "quipu_settings.json",
  content = function(file) save_mapping_config(field_mapping(), rv$elementos, file))
output$studio_dl_config <- downloadHandler(
  filename = function() "quipu_settings.json",
  content = function(file) {
    snapshot <- isolate(studio_export_snapshot())
    mapping <- if (identical(snapshot$purpose, "settings"))
      snapshot$mapping else field_mapping()
    elements <- if (identical(snapshot$purpose, "settings"))
      snapshot$elements else rv$elementos
    save_mapping_config(mapping, elements, file)
  })
