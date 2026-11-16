# Fase 7: diagnóstico exclusivo de dxpdf.
# PDF de Certificate se construye desde su imagen y no utiliza este motor.
pdf_engine <- reactive({
  pdf_detection_revision()
  detectar_motor_pdf("dxpdf")
})
output$ch_pdf_engine_status <- renderText({
  if (nzchar(pdf_engine()))
    "PDF converter: dxpdf (local Python). Ready for testing."
  else
    "dxpdf was not detected. Install dxpdf in your local Python environment."
})
output$vista_ui <- renderUI({
  if (!identical(rv$tipo, "word")) return(NULL)
  if (!nzchar(pdf_engine())) {
    return(div(class = "ch-word-pdf-setup",
      h5("dxpdf is required for Word PDF preview"),
      p("Install dxpdf in the Python environment accessible to Quipu."),
      actionButton("ch_pdf_settings_jump", "Open Word settings", class = "btn-outline-primary btn-sm")))
  }
  # Never depend on rv$plantilla here: another uploaded DOCX must not
  # destroy the mounted viewer, its current page or its pending PDF request.
  tagList(
    div(id = "chasqui_preview_empty", class = "qp-pdf-empty",
        "Choose a Word template to preview the PDF."),
    div(id = "chasqui_preview_status", class = "small", hidden = "hidden", role = "alert"),
    div(id = "chasqui_preview_busy", hidden = "hidden", role = "status", "Updating PDF preview..."),
    div(id = "chasqui_pdfjs_shell", class = "qp-pdfjs-shell", hidden = "hidden",
      div(class = "qp-pdfjs-toolbar", role = "toolbar", `aria-label` = "PDF preview controls",
        tags$span(class = "qp-pdfjs-title", "Quipu PDF"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "prev",
                    title = "Previous page", `aria-label` = "Previous page", "‹"),
        tags$input(id = "chasqui_pdfjs_page", class = "qp-pdfjs-page-input",
                   type = "number", value = "1", min = "1", step = "1", `aria-label` = "Page number"),
        tags$span(id = "chasqui_pdfjs_count", class = "qp-pdfjs-count", "/ 0"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "next",
                    title = "Next page", `aria-label` = "Next page", "›"),
        div(class = "qp-pdfjs-toolbar-divider"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "zoom-out",
                    title = "Zoom out", `aria-label` = "Zoom out", "−"),
        tags$span(id = "chasqui_pdfjs_zoom", class = "qp-pdfjs-count", "125%"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "zoom-in",
                    title = "Zoom in", `aria-label` = "Zoom in", "+"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "fit",
                    title = "Fit page width", "Fit"),
        div(class = "qp-pdfjs-toolbar-spacer"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "download",
                    title = "Download current PDF", `aria-label` = "Download PDF", "↓"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "print",
                    title = "Open PDF for printing", `aria-label` = "Print PDF", "⎙"),
        tags$button(type = "button", class = "qp-pdfjs-btn qp-pdfjs-original",
                    `data-qp-pdf-action` = "native", title = "Original browser PDF viewer", "Original")
      ),
      div(id = "chasqui_pdfjs_scroll", class = "qp-pdfjs-scroll", tabindex = "0",
          role = "region", `aria-label` = "Word document PDF pages")),
    div(id = "chasqui_pdf_native", class = "qp-pdf-native",
      tags$button(id = "chasqui_pdf_native_back", type = "button", hidden = "hidden",
                  class = "qp-pdf-native-back", `data-qp-pdf-action` = "back",
                  "← Back to continuous preview"),
      tags$iframe(id = "chasqui_pdf_viewer", title = "Word document PDF preview",
                  class = "chasqui-pdf-viewer")))
})
observeEvent(input$ch_pdf_settings_jump, {
  session$sendCustomMessage("chasqui_word_settings", list())
})
observeEvent(input$ch_pdf_check, {
  pdf_test_status(NULL)
  pdf_detection_revision(pdf_detection_revision() + 1L)
  if (nzchar(pdf_engine())) {
    showNotification("dxpdf was detected. Run Test dxpdf to verify conversion.", type = "message")
  } else {
    showNotification("dxpdf was not detected in Python.", type = "warning")
  }
})
output$ch_pdf_test_status <- renderText(pdf_test_status())
observeEvent(input$ch_pdf_test, {
  req(local_addin)
  if (!nzchar(pdf_engine())) {
    pdf_test_status("dxpdf was not detected. Install dxpdf in the Python environment used by Quipu.")
    return()
  }
  tmp <- tempfile("quipu_dxpdf_test_")
  dir.create(tmp)
  on.exit(unlink(tmp, recursive = TRUE, force = TRUE), add = TRUE)
  example <- system.file("plantillas", "oficio_invitacion.docx", package = "quipu")
  checked <- tryCatch({
    pdf <- docx_a_pdf(example, tmp, motor = "dxpdf")
    if (length(pdf) != 1L || !isTRUE(file.info(pdf[[1L]])$size > 0))
      stop("dxpdf did not create a valid PDF.")
    TRUE
  }, error = identity)
  if (inherits(checked, "error"))
    pdf_test_status(paste("dxpdf conversion test failed:", conditionMessage(checked)))
  else
    pdf_test_status("dxpdf conversion test passed: a DOCX was exported to PDF.")
})
