# dxpdf detection and PDF viewer controls

pdf_engine <- reactive({
  pdf_detection_revision()
  detect_pdf_engine("dxpdf")
})
output$qp_pdf_engine_status <- renderText({
  if (nzchar(pdf_engine()))
    t("ui.pdf.ready")
  else
    t("ui.pdf.not_installed")
})
output$vista_ui <- renderUI({
  if (!identical(rv$tipo, "word")) return(NULL)
  if (!nzchar(pdf_engine())) {
    status <- pdf_test_status()
    # Keep the first-use action available even if the user dismisses the modal.
    # An installation is never launched by rendering this UI.
    # Without a converter the document is still shown page by page.
    if (!isTRUE(local_addin)) return(uiOutput("quipu_word_pages"))
    return(tagList(uiOutput("quipu_word_pages"), div(class = "qp-word-pdf-setup",
      h5(t("ui.pdf.required")),
      p(t("ui.pdf.first_use_body")),
      if (isTRUE(local_addin)) {
        if (is.null(pdf_setup_task()))
          actionButton("qp_pdf_setup_inline", t("ui.pdf.first_use_setup"),
            class = "btn-primary btn-sm")
        else div(role = "status", t("ui.pdf.setup_busy"))
      } else {
        p(t("ui.pdf.setup_local_only"))
      },
      if (is.list(status) && is.character(status$key) &&
          length(status$key) == 1L)
        p(class = "small", role = "status", t(status$key)))))
  }
  # Never depend on rv$plantilla here: another uploaded DOCX must not
  # destroy the mounted viewer, its current page or its pending PDF request.
  tagList(
    div(id = "quipu_preview_empty", class = "qp-pdf-empty",
        t("ui.pdf.empty")),
    div(id = "quipu_preview_status", class = "small", hidden = "hidden", role = "alert"),
    div(id = "quipu_preview_busy", hidden = "hidden", role = "status", t("ui.pdf.updating")),
    div(id = "quipu_pdfjs_shell", class = "qp-pdfjs-shell", hidden = "hidden",
      div(class = "qp-pdfjs-toolbar", role = "toolbar", `aria-label` = t("ui.pdf.controls"),
        tags$span(class = "qp-pdfjs-title", "Quipu PDF"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "prev",
                    title = t("ui.pdf.prev"), `aria-label` = t("ui.pdf.prev"), "‹"),
        tags$input(id = "quipu_pdfjs_page", class = "qp-pdfjs-page-input",
                   type = "number", value = "1", min = "1", step = "1", `aria-label` = t("ui.pdf.page")),
        tags$span(id = "quipu_pdfjs_count", class = "qp-pdfjs-count", "/ 0"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "next",
                    title = t("ui.pdf.next"), `aria-label` = t("ui.pdf.next"), "›"),
        div(class = "qp-pdfjs-toolbar-divider"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "zoom-out",
                    title = t("ui.pdf.zoom_out"), `aria-label` = t("ui.pdf.zoom_out"), "−"),
        tags$span(id = "quipu_pdfjs_zoom", class = "qp-pdfjs-count", "125%"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "zoom-in",
                    title = t("ui.pdf.zoom_in"), `aria-label` = t("ui.pdf.zoom_in"), "+"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "fit",
                    title = t("ui.pdf.fit_width"), t("ui.pdf.fit_width")),
        div(class = "qp-pdfjs-toolbar-spacer"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "download",
                    title = t("ui.pdf.download_current"), `aria-label` = t("ui.pdf.download"), "↓"),
        tags$button(type = "button", class = "qp-pdfjs-btn", `data-qp-pdf-action` = "print",
                    title = t("ui.pdf.print_open"), `aria-label` = t("ui.pdf.print"), "⎙"),
        tags$button(type = "button", class = "qp-pdfjs-btn qp-pdfjs-original",
                    `data-qp-pdf-action` = "native", title = t("ui.pdf.browser"), t("ui.pdf.original"))
      ),
      div(id = "quipu_pdfjs_scroll", class = "qp-pdfjs-scroll", tabindex = "0",
          role = "region", `aria-label` = t("ui.pdf.pages"))),
    div(id = "quipu_pdf_native", class = "qp-pdf-native",
      tags$button(id = "quipu_pdf_native_back", type = "button", hidden = "hidden",
                  class = "qp-pdf-native-back", `data-qp-pdf-action` = "back",
                  t("ui.pdf.back")),
      tags$iframe(id = "quipu_pdf_viewer", title = t("ui.pdf.docx_preview"),
                  class = "quipu-pdf-viewer")))
})
# A local user sees the offer only on first entry into the Word workspace
# during this session, and only if dxpdf cannot already be used. Dismissing
# the offer never triggers installation; Word retains an inline setup action.
pdf_setup_offered <- reactiveVal(FALSE)
observeEvent(list(input$nav, input$tipo, pdf_detection_revision()), {
  if (isTRUE(pdf_setup_offered()) ||
      !identical(input$nav, "template") ||
      !identical(input$tipo, "word") ||
      !isTRUE(local_addin) || nzchar(pdf_engine())) return()
  pdf_setup_offered(TRUE)
  showModal(modalDialog(
    title = t("ui.pdf.first_use_title"),
    p(t("ui.pdf.first_use_body")),
    footer = tagList(
      modalButton(t("ui.pdf.first_use_later")),
      actionButton("qp_pdf_setup_first_use", t("ui.pdf.first_use_setup"),
        class = "btn-primary")),
    easyClose = TRUE
  ))
}, ignoreInit = FALSE)

# Prepare dxpdf without blocking the Shiny event loop. This is permitted
# only for local sessions because installation downloads executable code.
pdf_setup_task <- reactiveVal(NULL)
.qp_begin_pdf_setup <- function() {
  if (!isTRUE(local_addin)) {
    pdf_test_status(list(key = "ui.pdf.setup_local_only"))
    return()
  }
  if (!is.null(pdf_setup_task())) return()
  if (nzchar(pdf_engine())) {
    pdf_test_status(list(key = "ui.pdf.dxpdf_detected"))
    return()
  }
  pdf_test_status(list(key = "ui.pdf.setup_started"))
  task <- tryCatch(QuipuDocs:::.start_dxpdf_setup(), error = identity)
  if (inherits(task, "error")) {
    message("Quipu dxpdf setup: ", conditionMessage(task))
    pdf_test_status(list(key = "ui.pdf.setup_failed"))
    return()
  }
  pdf_setup_task(task)
}
# All three user-initiated actions share the same guarded installer.
observeEvent(input$qp_pdf_setup, .qp_begin_pdf_setup())
observeEvent(input$qp_pdf_setup_inline, .qp_begin_pdf_setup())
observeEvent(input$qp_pdf_setup_first_use, {
  removeModal()
  .qp_begin_pdf_setup()
})
observe({
  task <- pdf_setup_task()
  if (is.null(task)) return()
  shiny::invalidateLater(750, session)
  if (task$process$is_alive()) {
    if (as.numeric(difftime(Sys.time(), task$started_at, units = "secs")) < 900) return()
    task$process$kill()
    message("Quipu dxpdf setup: installation timed out after 900 seconds.")
  }
  result <- tryCatch(QuipuDocs:::.finish_dxpdf_setup(task), error = identity)
  pdf_setup_task(NULL)
  pdf_detection_revision(pdf_detection_revision() + 1L)
  if (inherits(result, "error")) {
    message("Quipu dxpdf setup: ", conditionMessage(result))
    pdf_test_status(list(key = "ui.pdf.setup_failed"))
  } else {
    pdf_test_status(list(key = "ui.pdf.setup_ok"))
    showNotification(t("ui.pdf.setup_ok"), type = "message", duration = 8)
  }
})
session$onSessionEnded(function() {
  task <- isolate(pdf_setup_task())
  if (!is.null(task)) {
    if (task$process$is_alive()) task$process$kill()
    unlink(task$temp_dir, recursive = TRUE, force = TRUE)
  }
})
observeEvent(input$qp_pdf_check, {
  pdf_test_status(NULL)
  pdf_detection_revision(pdf_detection_revision() + 1L)
  if (nzchar(pdf_engine())) {
    showNotification(t("ui.pdf.dxpdf_detected"), type = "message")
  } else {
    showNotification(t("ui.pdf.dxpdf_missing"), type = "warning")
  }
})
output$qp_pdf_test_status <- renderText({
  status <- pdf_test_status()
  if (is.list(status) && is.character(status$key)) t(status$key)
  else status
})
observeEvent(input$qp_pdf_test, {
  req(local_addin)
  if (!nzchar(pdf_engine())) {
    pdf_test_status(list(key = "ui.pdf.missing_diagnostic"))
    return()
  }
  tmp <- tempfile("quipu_dxpdf_test_")
  dir.create(tmp)
  on.exit(unlink(tmp, recursive = TRUE, force = TRUE), add = TRUE)
  example <- system.file("templates", "invitation_letter.docx", package = "QuipuDocs")
  checked <- tryCatch({
    pdf <- convert_docx_to_pdf(example, tmp, engine = "dxpdf")
    if (length(pdf) != 1L || !isTRUE(file.info(pdf[[1L]])$size > 0))
      stop(t("ui.pdf.invalid_test_output"))
    TRUE
  }, error = identity)
  if (inherits(checked, "error"))
    pdf_test_status(list(key = "ui.pdf.test_failed"))
  else
    pdf_test_status(list(key = "ui.pdf.test_ok"))
})
