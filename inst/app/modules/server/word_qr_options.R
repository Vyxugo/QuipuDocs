# Word QR controls and export format selection

  export_mode <- reactive({
    if (identical(input$tipo %||% rv$tipo, "imagen")) "imagen" else "word"
  })
  allowed_export_formats <- reactive({
    if (identical(export_mode(), "word")) c("docx", "pdf")
    else c("png", "jpg", "pdf")
  })
  selected_export_formats <- reactive({
    intersect(input$formatos %||% character(), allowed_export_formats())
  })
  template_matches_export <- reactive({
    !is.null(rv$plantilla) && identical(rv$tipo, export_mode()) &&
      identical(QuipuDocs:::.detect_template_type(rv$plantilla),
                if (identical(export_mode(), "imagen")) "image" else "word")
  })
  observeEvent(export_mode(), {
    if (identical(export_mode(), "word")) {
      updateCheckboxGroupInput(session, "formatos",
        choices = stats::setNames(c("docx", "pdf"),
          c(t("ui.export.word"), t("ui.export.pdf"))),
        selected = "docx")
    } else {
      updateCheckboxGroupInput(session, "formatos",
        choices = stats::setNames(c("png", "jpg", "pdf"),
          c(t("ui.export.png"), t("ui.export.jpeg"), t("ui.export.pdf"))),
        selected = "png")
    }
  }, ignoreInit = FALSE)
  output$qp_export_mode_info <- renderUI({
    mode <- export_mode()
      if (!template_matches_export()) {
      p(class = "qp-export-mode-warning", role = "status",
        if (identical(mode, "word")) t("ui.export.select_word")
        else t("ui.export.select_certificate"))
    } else {
      p(class = "qp-export-mode-status", role = "status",
        if (identical(mode, "word")) t("ui.export.word_mode")
        else t("ui.export.certificate_mode"))
    }
  })
  qr_locations <- reactive({
    req(rv$plantilla, identical(rv$tipo, "word"))
    tryCatch(QuipuDocs:::.template_qr_locations(rv$plantilla,
                                     qr_fields = names(field_render_types())[field_render_types() == "qr"]),
             error = function(e) {
      # An unsupported/corrupt file must not silently hide the legacy size
      # control. Actual generation still validates the document separately.
      list(in_shape = FALSE, outside_shape = TRUE)
    })
  })
  # QR controls existed in the server but were not mounted in the Word UI.
  # Expose them only when a Word field is actually configured as a QR code.
  output$word_qr_options <- renderUI({
    if (!identical(rv$tipo, "word") || !any(field_render_types() == "qr")) return(NULL)
    bslib::accordion(open = FALSE, id = "acc_word_qr",
      bslib::accordion_panel(t("ui.qr.appearance"), uiOutput("qr_cm_ui")))
  })
  output$qr_cm_ui <- renderUI({
    if (!identical(rv$tipo, "word") || !any(field_render_types() == "qr")) return(NULL)
    ubicaciones <- qr_locations()
    tagList(
      if (isTRUE(ubicaciones$outside_shape)) numericInput(
        "qr_cm", t("ui.qr.size"), isolate(input$qr_cm) %||% 3,
        min = 1, max = 10, step = 0.5, width = "220px"),
      if (isTRUE(ubicaciones$in_shape)) helpText(
        t("ui.qr.shape_size")),
      selectInput("qr_fondo", t("ui.qr.background"),
                  choices = stats::setNames(c("white", "transparent"),
          c(t("ui.qr.white"), t("ui.qr.transparent"))),
                  selected = isolate(input$qr_fondo) %||% "white"),
      textInput("qr_color", t("ui.qr.color"),
                value = isolate(input$qr_color) %||% "#000000",
                placeholder = "#000000"),
      if (isTRUE(ubicaciones$in_shape)) selectInput(
        "qr_borde", t("ui.qr.border"),
        choices = stats::setNames(c("match", "template", "none"),
          c(t("ui.qr.border_match"), t("ui.qr.border_preserve"),
            t("ui.qr.no_border"))),
        selected = isolate(input$qr_borde) %||% "match"),
      helpText(t("ui.qr.help"))
    )
  })
  output$image_cm_ui <- renderUI(NULL)  # Sizing is configured per field above.
