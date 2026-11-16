# Asignación final de datos y configuración de documentos

datos_map <- function(filas = NULL) {
  d <- rv$datos
  if (!is.null(d) && !is.null(filas)) d <- quipu:::.filtrar_datos_imagenes(d, filas)
  mapear_datos(d, campos(), mapeo())
}

observeEvent(input$up_config, {
  cfg <- tryCatch(leer_config(input$up_config$datapath), error = function(e) { aviso(paste("Could not read the settings file:", conditionMessage(e))); NULL })
  if (is.null(cfg)) return()
  if (length(cfg$elementos) && identical(rv$tipo, "imagen")) {
    rv$selected_element_id <- NULL
    rv$elementos <- quipu:::.normalizar_elementos_diseno(cfg$elementos)
  }
  cols <- names(rv$datos)
  rv$render_import <- list()
  for (x in intersect(names(cfg$mapeo), campos())) {
    m <- cfg$mapeo[[x]]
    es_col <- identical(m$origen, "columna") && isTRUE(m$valor %in% cols)
    fuente <- if (es_col) m$valor else if (identical(m$origen, "hoy")) HOY else MANUAL
    # An old settings file without render_as retains the qr_* convention.
    tipo <- tryCatch(if (!is.null(m$render_as)) quipu:::normalizar_render_as(m$render_as)
      else tipo_inicial_campo(x, fuente), error = function(e) "text")
    rv$render_import[[x]] <- list(tipo = tipo, fuente = fuente,
                                  image_fit = m$image_fit %||% "fit",
                                  image_width_cm = m$image_width_cm %||% 5,
                                  preserve_shape_border = isTRUE(m$preserve_shape_border))
    updateSelectInput(session, paste0("map_", x), selected = fuente)
    updateSelectInput(session, paste0("render_", x), selected = tipo)
    updateSelectInput(session, paste0("image_fit_", x), selected = m$image_fit %||% "fit")
    updateCheckboxInput(session, paste0("image_border_", x),
                        value = isTRUE(m$preserve_shape_border))
    updateNumericInput(session, paste0("image_width_", x), value = m$image_width_cm %||% 5)
    if (identical(m$origen, "manual")) updateTextInput(session, paste0("man_", x), value = m$valor %||% "")
  }
  if (identical(rv$tipo, "imagen")) {
    imported <- list()
    manual_values <- rv$studio_manuals
    for (field in intersect(names(cfg$mapeo), campos())) {
      mapping <- cfg$mapeo[[field]]
      imported[[field]] <- if (identical(mapping$origen, "columna") &&
        mapping$valor %in% names(rv$datos)) mapping$valor
      else if (identical(mapping$origen, "hoy")) HOY else MANUAL
      if (identical(mapping$origen, "manual"))
        manual_values[[field]] <- mapping$valor %||% ""
    }
    rv$studio_explicit <- union(rv$studio_explicit, names(imported))
    rv$studio_latest_field <- NULL
    rv$studio_sources <- utils::modifyList(rv$studio_sources, imported)
    rv$studio_manuals <- manual_values
  }
  aviso("Settings loaded.", "message")
})
output$dl_config <- downloadHandler(
  filename = function() "quipu_settings.json",
  content = function(file) guardar_config(mapeo(), rv$elementos, file))

output$studio_dl_config <- downloadHandler(
  filename = function() "quipu_settings.json",
  content = function(file) guardar_config(mapeo(), rv$elementos, file))
observeEvent(input$studio_up_config, {
  cfg <- tryCatch(leer_config(input$studio_up_config$datapath),
    error = function(e) {aviso(conditionMessage(e)); NULL})
  if (is.null(cfg)) return()
  if (length(cfg$elementos) && identical(rv$tipo, "imagen")) {
    rv$selected_element_id <- NULL
    rv$elementos <- quipu:::.normalizar_elementos_diseno(cfg$elementos)
  }
  cols <- names(rv$datos)
  for (x in intersect(names(cfg$mapeo), campos())) {
    m <- cfg$mapeo[[x]]
    source <- if (identical(m$origen, "columna") && m$valor %in% cols)
      m$valor else if (identical(m$origen, "hoy")) HOY else MANUAL
    updateSelectInput(session, paste0("map_", x), selected = source)
    if (identical(source, MANUAL))
      updateTextInput(session, paste0("man_", x), value = m$valor %||% "")
  }
  if (identical(rv$tipo, "imagen")) {
    imported <- list()
    manual_values <- rv$studio_manuals
    for (field in intersect(names(cfg$mapeo), campos())) {
      mapping <- cfg$mapeo[[field]]
      imported[[field]] <- if (identical(mapping$origen, "columna") &&
        mapping$valor %in% names(rv$datos)) mapping$valor
      else if (identical(mapping$origen, "hoy")) HOY else MANUAL
      if (identical(mapping$origen, "manual"))
        manual_values[[field]] <- mapping$valor %||% ""
    }
    rv$studio_explicit <- union(rv$studio_explicit, names(imported))
    rv$studio_latest_field <- NULL
    rv$studio_sources <- utils::modifyList(rv$studio_sources, imported)
    rv$studio_manuals <- manual_values
  }
  aviso("Settings loaded.", "message")
})
