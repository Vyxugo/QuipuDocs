# Opciones de QR para plantillas Word

  # A workspace may be selected before its template is loaded. The user's
  # choice (not the previously loaded template) controls available formats.
  modo_exportacion <- reactive({
    if (identical(input$tipo %||% rv$tipo, "imagen")) "imagen" else "word"
  })
  formatos_permitidos_exportacion <- reactive({
    if (identical(modo_exportacion(), "word")) c("docx", "pdf")
    else c("png", "jpg", "pdf")
  })
  formatos_seleccionados_exportacion <- reactive({
    intersect(input$formatos %||% character(), formatos_permitidos_exportacion())
  })
  plantilla_coincide_exportacion <- reactive({
    !is.null(rv$plantilla) && identical(rv$tipo, modo_exportacion()) &&
      identical(quipu:::.tipo_plantilla(rv$plantilla), modo_exportacion())
  })
  observeEvent(modo_exportacion(), {
    if (identical(modo_exportacion(), "word")) {
      updateCheckboxGroupInput(session, "formatos",
        choices = c("Word (.docx)" = "docx", "PDF (.pdf)" = "pdf"),
        selected = "docx")
    } else {
      updateCheckboxGroupInput(session, "formatos",
        choices = c("PNG image (.png)" = "png", "JPEG image (.jpg)" = "jpg", "PDF (.pdf)" = "pdf"),
        selected = "png")
    }
  }, ignoreInit = FALSE)
  output$qp_export_mode_info <- renderUI({
    mode <- modo_exportacion()
    label <- if (identical(mode, "word")) "Word" else "Certificate"
    if (!plantilla_coincide_exportacion()) {
      p(class = "qp-export-mode-warning", role = "status",
        paste0(label, " export: choose a matching ",
               if (identical(mode, "word")) "Word template (.docx)." else "certificate background (PNG/JPG)."))
    } else {
      p(class = "qp-export-mode-status", role = "status",
        paste0("Exporting ", label, " documents."))
    }
  })
  qr_ubicaciones <- reactive({
    req(rv$plantilla, identical(rv$tipo, "word"))
    tryCatch(quipu:::.ubicaciones_qr_plantilla(rv$plantilla,
                                     campos_qr = names(render_as_campos())[render_as_campos() == "qr"]),
             error = function(e) {
      # An unsupported/corrupt file must not silently hide the legacy size
      # control. Actual generation still validates the document separately.
      list(en_forma = FALSE, fuera_forma = TRUE)
    })
  })
  # QR controls existed in the server but were not mounted in the Word UI.
  # Expose them only when a Word field is actually configured as a QR code.
  output$word_qr_options <- renderUI({
    if (!identical(rv$tipo, "word") || !any(render_as_campos() == "qr")) return(NULL)
    bslib::accordion(open = FALSE, id = "acc_word_qr",
      bslib::accordion_panel("QR size & appearance", uiOutput("qr_cm_ui")))
  })
  output$qr_cm_ui <- renderUI({
    if (!identical(rv$tipo, "word") || !any(render_as_campos() == "qr")) return(NULL)
    ubicaciones <- qr_ubicaciones()
    tagList(
      if (isTRUE(ubicaciones$fuera_forma)) numericInput(
        "qr_cm", "QR size outside shapes (cm)", isolate(input$qr_cm) %||% 3,
        min = 1, max = 10, step = 0.5, width = "220px"),
      if (isTRUE(ubicaciones$en_forma)) helpText(
        "QR codes inside Word shapes use the shape size automatically (including the quiet zone)."),
      selectInput("qr_fondo", "QR background",
                  choices = c("White (recommended)" = "white",
                              "Transparent (light background only)" = "transparent"),
                  selected = isolate(input$qr_fondo) %||% "white"),
      textInput("qr_color", "QR color (hex)",
                value = isolate(input$qr_color) %||% "#000000",
                placeholder = "#000000"),
      if (isTRUE(ubicaciones$en_forma)) selectInput(
        "qr_borde", "QR shape border",
        choices = c("Match QR background (default)" = "match",
                    "Keep template border and fill" = "template",
                    "No border" = "none"),
        selected = isolate(input$qr_borde) %||% "match"),
      helpText("Dark QR colors scan best. The white QR background includes a four-module quiet zone.")
    )
  })
  output$image_cm_ui <- renderUI(NULL)  # Sizing is configured per field above.
