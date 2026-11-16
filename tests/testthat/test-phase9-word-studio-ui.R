# Phase 9: one Word PDF preview, with explicit local Windows setup.
# Static checks do not install external software or require Internet.
.phase9_app_file <- function(path) {
  filename <- system.file("app", path, package = "quipu")
  stopifnot(nzchar(filename))
  paste(readLines(filename, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("Word Studio retains data bindings and certificate isolation", {
  ui <- .phase9_app_file("ui.R")
  for (id in c("up_docx", "usar_oficio", "mapeo", "fila_prev_word",
               "vista_ui", "pie_vista_word", "up_config", "dl_config",
               "acc_campos", "ed_campo", "ed_renombrar", "ed_quitar",
               "ag_agregar", "ch_studio_export_card", "formatos", "generar",
               "dl_zip", "dl_uno", "studio_canvas_shell")) {
    expect_true(grepl(paste0('"', id, '"'), ui, fixed = TRUE),
                info = paste("Missing Word/certificate control:", id))
  }
  expect_match(ui, 'class = "ch-word-workspace"', fixed = TRUE)
  expect_match(ui, 'id = "ch_word_export_jump"', fixed = TRUE)
  expect_match(ui, 'id = "ch_word_fields_jump"', fixed = TRUE)
  expect_match(ui, 'id = "ch_word_sidebar_splitter"', fixed = TRUE)
  expect_false(grepl('ch-word-preview-topbar', ui, fixed = TRUE))
  expect_match(ui, 'class = "ch-word-quick-actions"', fixed = TRUE)
  expect_match(ui, '`data-word-pane` = "fields"', fixed = TRUE)
  expect_match(ui, '`data-word-pane` = "settings"', fixed = TRUE)
  expect_match(ui, 'uiOutput("word_qr_options")', fixed = TRUE)
})

test_that("Only generated, private PDFs appear in the Word preview", {
  ui <- .phase9_app_file("ui.R")
  server <- .codigo_servidor_modular()
  js <- .phase9_app_file(file.path("www", "quipu.js"))
  pdf_js <- .phase9_app_file(file.path("www", "quipu-pdf.js"))
  css <- .phase9_app_file(file.path("www", "quipu.css"))
  expect_false(grepl('uiOutput("modo_vista_ui")', ui, fixed = TRUE))
  expect_false(grepl('docx-preview.min.js', ui, fixed = TRUE))
  expect_false(grepl('input$modo_vista', server, fixed = TRUE))
  expect_false(grepl('output$vista_html <-', server, fixed = TRUE))
  expect_false(grepl('chasqui_docx_viewer', server, fixed = TRUE))
  expect_false(grepl('window.docx', js, fixed = TRUE))
  expect_match(server, 'docx_a_pdf(candidate, preview_dir,', fixed = TRUE)
  expect_match(server, 'motor = "dxpdf"', fixed = TRUE)
  expect_false(grepl('permitir_word = local_addin', server, fixed = TRUE))
  expect_match(server, 'preview_files$old_files', fixed = TRUE)
  expect_match(server, 'cached <- identical(preview_files$args, a)', fixed = TRUE)
  expect_match(server, 'preview_pdf_url <- session$registerDataObj(', fixed = TRUE)
  expect_match(server, '"Cache-Control" = "no-store"', fixed = TRUE)
  expect_match(server, 'tags$iframe(id = "chasqui_pdf_viewer"', fixed = TRUE)
  expect_match(pdf_js, '#toolbar=1&navpanes=0&zoom=100', fixed = TRUE)
  expect_match(css, '.ch-word-preview-stage .chasqui-pdf-viewer {flex:1 1 auto; min-height:0;}', fixed = TRUE)
})

test_that("Failed Word preview attempts cannot reuse a locked DOCX path", {
  server <- .codigo_servidor_modular()
  # Failed conversions used to leave document-1.docx open in Windows, and the
  # next attempt rewrote that same path. Use a fresh filename every time.
  expect_match(server, 'candidate <- tempfile(', fixed = TRUE)
  expect_match(server, 'tmpdir = preview_dir, fileext = ".docx"', fixed = TRUE)
  expect_match(server, 'tools::file_path_sans_ext(basename(candidate))', fixed = TRUE)
  expect_false(grepl('candidate <- file.path(preview_dir, paste0("document-", revision, ".docx"))',
                     server, fixed = TRUE))
  expect_match(server, 'cached <- identical(preview_files$args, a)', fixed = TRUE)
})

test_that("dxpdf diagnosis is explicit and never installs third-party programs", {
  server <- .codigo_servidor_modular()
  description <- readLines(system.file("DESCRIPTION", package = "quipu"), warn = FALSE)
  expect_true(any(grepl("processx", description, fixed = TRUE)))
  expect_match(server, 'observeEvent(input$ch_pdf_check', fixed = TRUE)
  expect_match(server, 'observeEvent(input$ch_pdf_test', fixed = TRUE)
  expect_match(server, 'docx_a_pdf(example, tmp, motor = "dxpdf")', fixed = TRUE)
  expect_false(grepl('observeEvent(input$ch_pdf_install_confirm', server, fixed = TRUE))
  expect_false(grepl('TheDocumentFoundation.LibreOffice', server, fixed = TRUE))
  expect_false(grepl('processx::process$new(', server, fixed = TRUE))
})

test_that("PDF conversion failure never silently switches to HTML", {
  server <- .codigo_servidor_modular()
  js <- .phase9_app_file(file.path("www", "quipu-pdf.js"))
  expect_match(server, 'list(error = conditionMessage(e))', fixed = TRUE)
  expect_match(server, 'session$sendCustomMessage("chasqui_preview_error"', fixed = TRUE)
  expect_false(grepl('updateRadioButtons(session, "modo_vista"', server, fixed = TRUE))
  expect_false(grepl('frame.removeAttribute(\'src\')', js, fixed = TRUE))
  expect_match(js, 'busy(false)', fixed = TRUE)
})

test_that("Template navbar spacing stays scoped to Word and Certificate", {
  css <- .phase9_app_file(file.path("www", "quipu.css"))
  expect_match(css,
    'body.bslib-page-navbar:has(> .container-fluid > .tab-content > .tab-pane.active[data-value="template"]) > nav.navbar {',
    fixed = TRUE)
})

test_that("the retired LibreOffice discovery API cannot activate a converter", {
  expect_identical(buscar_soffice(), "")
  expect_identical(buscar_soffice("/nonexistent", estricto = TRUE), "")
  expect_identical(detectar_motor_pdf("libreoffice"), "")
  expect_identical(detectar_motor_pdf("word", permitir_word = TRUE), "")
})

test_that("Word settings no longer read obsolete local PDF preferences", {
  server <- .codigo_servidor_modular()
  expect_false(grepl('pdf_saved$motor', server, fixed = TRUE))
  expect_false(grepl('pdf_saved$soffice', server, fixed = TRUE))
  expect_false(grepl('updateSelectInput(session, "ch_pdf_motor"', server, fixed = TRUE))
  expect_match(server, 'pdf_detection_revision <- reactiveVal(0L)', fixed = TRUE)
})

test_that("DXPDF settings are the only supported engine in Word", {
  ui <- .phase9_app_file("ui.R")
  server <- .codigo_servidor_modular()
  for (id in c('ch_pdf_check', 'ch_pdf_test', 'ch_pdf_engine_status'))
    expect_match(ui, paste0('"', id, '"'), fixed = TRUE)
  for (id in c('ch_pdf_motor', 'ch_pdf_soffice', 'ch_pdf_install_button'))
    expect_false(grepl(paste0('"', id, '"'), ui, fixed = TRUE))
  expect_match(server, 'detectar_motor_pdf("dxpdf")', fixed = TRUE)
  expect_match(server, 'motor = "dxpdf"', fixed = TRUE)
  expect_false(grepl('motor = "libreoffice"', server, fixed = TRUE))
})

test_that("retired engine names fail explicitly and only dxpdf is detectable", {
  expect_identical(detectar_motor_pdf("word", permitir_word = TRUE), "")
  expect_identical(detectar_motor_pdf("libreoffice"), "")
  expect_error(docx_a_pdf("missing.docx", tempdir(), motor = "word"), "retirado")
  expect_error(docx_a_pdf("missing.docx", tempdir(), motor = "libreoffice"), "retirado")
  expect_true(detectar_motor_pdf("auto") %in% c("", "dxpdf"))
})

test_that("Word preview calls dxpdf and preserves a prior successful preview", {
  server <- .codigo_servidor_modular()
  expect_match(server, 'docx_a_pdf(candidate, preview_dir,', fixed = TRUE)
  expect_match(server, 'motor = "dxpdf"', fixed = TRUE)
  expect_match(server, 'preview_files$old_files', fixed = TRUE)
  expect_match(server, 'session$sendCustomMessage("chasqui_preview_error"', fixed = TRUE)
  expect_false(grepl('pdf_word_failure', server, fixed = TRUE))
  expect_false(grepl('word_timeout = 30', server, fixed = TRUE))
})
