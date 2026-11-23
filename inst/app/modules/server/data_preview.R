# Data preview and status summary

output$continuar_datos <- renderUI({
  if (is.null(rv$datos)) return(NULL)
  div(class = "qp-data-continue",
    actionButton("ir_plantilla", tagList(t("ui.data.continue"), icon("arrow-right")),
      class = "btn-primary btn-sm"))
})
output$datos_error <- renderUI({
  error <- data_error()
  if (is.null(error)) return(NULL)
  div(class = "qp-data-error", role = "alert", icon("triangle-exclamation"),
    " ", if (inherits(error, "condition")) localize_error(error) else error)
})
output$tabla <- DT::renderDT({
  S(rv$datos)
  tabla <- rv$datos
  fotos <- attr(tabla, "quipu_embedded_images")
  if (is.data.frame(fotos) && nrow(fotos) &&
      all(c("data_row", "column") %in% names(fotos))) {
    for (i in seq_len(nrow(fotos))) {
      fila <- fotos$data_row[[i]]
      col <- fotos$column[[i]]
      if (!is.na(fila) && !is.na(col) && fila >= 1L && fila <= nrow(tabla) &&
          col >= 1L && col <= ncol(tabla) && is.na(tabla[[col]][[fila]]))
        tabla[[col]][[fila]] <- t("ui.data.embedded_image")
    }
  }
  DT::datatable(tabla, rownames = FALSE,
    options = list(pageLength = 10, scrollX = TRUE, scrollY = "54vh",
      scrollCollapse = TRUE, autoWidth = TRUE, dom = "tip",
      columnDefs = list(list(targets = "_all", className = "qp-data-cell"))))
})
# Keep the preview active even if Shiny briefly marks the output as hidden.
# It must be ready on the first data load, without switching tabs.
outputOptions(output, "tabla", suspendWhenHidden = FALSE)

output$msg_datos <- renderUI({
  if (is.null(rv$datos))
    return(div(class = "qp-data-empty", icon("table"),
      t("ui.data.empty")))
  fotos <- attr(rv$datos, "quipu_embedded_images")
  n_fotos <- if (is.data.frame(fotos) && "status" %in% names(fotos))
    sum(fotos$status == "available", na.rm = TRUE) else 0L
  div(class = "qp-data-summary", role = "status",
    div(class = "qp-data-metric", strong(nrow(rv$datos)), span(t("ui.data.rows"))),
    div(class = "qp-data-metric", strong(ncol(rv$datos)), span(t("ui.data.columns"))),
    div(class = "qp-data-metric", strong(n_fotos), span(t("ui.data.images"))),
    span(class = "qp-data-loaded", icon("circle-check"), t("ui.data.loaded")))
})
observeEvent(rv$datos, {
  if (is.null(rv$datos) || !nrow(rv$datos)) return()
  n <- nrow(rv$datos)
  updateNumericInput(session, "fila_prev", max = n, value = 1)
  updateNumericInput(session, "fila_prev_word", max = n, value = 1)
  updateSelectizeInput(session, "el_campo", choices = unique(c(normalize_field_name(names(rv$datos)), "hoy", "n")))
})

output$txt_cargar <- renderText(if (identical(input$origen, "manual")) t("ui.data.use_manual") else t("ui.data.load"))
