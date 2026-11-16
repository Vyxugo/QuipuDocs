# Previsualización y resumen de datos

output$continuar_datos <- renderUI({
  if (is.null(rv$datos)) return(NULL)
  div(class = "ch-data-continue",
    actionButton("ir_plantilla", tagList("Continue to template ", icon("arrow-right")),
      class = "btn-primary btn-sm"))
})
output$datos_error <- renderUI({
  error <- data_error()
  if (is.null(error)) return(NULL)
  div(class = "ch-data-error", role = "alert", icon("triangle-exclamation"),
    " ", error)
})
output$tabla <- DT::renderDT({
  S(rv$datos)
  tabla <- rv$datos
  fotos <- attr(tabla, "chasqui_embedded_images")
  if (is.data.frame(fotos) && nrow(fotos)) {
    for (i in seq_len(nrow(fotos))) {
      fila <- fotos$data_row[[i]]
      col <- fotos$column[[i]]
      if (!is.na(fila) && col <= ncol(tabla) && is.na(tabla[[col]][[fila]]))
        tabla[[col]][[fila]] <- "[Embedded image]"
    }
  }
  DT::datatable(tabla, rownames = FALSE,
    options = list(pageLength = 10, scrollX = TRUE, scrollY = "54vh",
      scrollCollapse = TRUE, autoWidth = TRUE, dom = "tip",
      columnDefs = list(list(targets = "_all", className = "ch-data-cell"))))
})
output$msg_datos <- renderUI({
  if (is.null(rv$datos))
    return(div(class = "ch-data-empty", icon("table"),
      " No data yet. Choose a source and select Load data."))
  fotos <- attr(rv$datos, "chasqui_embedded_images")
  n_fotos <- if (is.data.frame(fotos) && "status" %in% names(fotos))
    sum(fotos$status == "available", na.rm = TRUE) else 0L
  div(class = "ch-data-summary", role = "status",
    div(class = "ch-data-metric", strong(nrow(rv$datos)), span("Rows")),
    div(class = "ch-data-metric", strong(ncol(rv$datos)), span("Columns")),
    div(class = "ch-data-metric", strong(n_fotos), span("Cell images")),
    span(class = "ch-data-loaded", icon("circle-check"), " Loaded"))
})
observeEvent(rv$datos, {
  n <- nrow(rv$datos)
  updateNumericInput(session, "fila_prev", max = n, value = 1)
  updateNumericInput(session, "fila_prev_word", max = n, value = 1)
  updateSelectizeInput(session, "el_campo", choices = unique(c(normalizar_nombre(names(rv$datos)), "hoy", "n")))
})

output$txt_cargar <- renderText(if (identical(input$origen, "manual")) "Use this table" else "Load data")
