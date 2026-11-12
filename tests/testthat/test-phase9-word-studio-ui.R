# Phase 9: one Word PDF preview, with explicit local Windows setup.
# Static checks do not install external software or require Internet.
.phase9_app_file <- function(path) {
  filename <- system.file("app", path, package = "chasqui")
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
  server <- .phase9_app_file("server.R")
  js <- .phase9_app_file(file.path("www", "chasqui.js"))
  css <- .phase9_app_file(file.path("www", "chasqui.css"))
  expect_false(grepl('uiOutput("modo_vista_ui")', ui, fixed = TRUE))
  expect_false(grepl('docx-preview.min.js', ui, fixed = TRUE))
  expect_false(grepl('input$modo_vista', server, fixed = TRUE))
  expect_false(grepl('output$vista_html <-', server, fixed = TRUE))
  expect_false(grepl('chasqui_docx_viewer', server, fixed = TRUE))
  expect_false(grepl('window.docx', js, fixed = TRUE))
  expect_match(server, 'docx_a_pdf(candidate, preview_dir)', fixed = TRUE)
  expect_match(server, 'preview_files$old_files', fixed = TRUE)
  expect_match(server, 'cached <- identical(preview_files$args, a)', fixed = TRUE)
  expect_match(server, 'preview_pdf_url <- session$registerDataObj(', fixed = TRUE)
  expect_match(server, '"Cache-Control" = "no-store"', fixed = TRUE)
  expect_match(server, 'tags$iframe(id = "chasqui_pdf_viewer"', fixed = TRUE)
  expect_match(js, '#toolbar=1&navpanes=0&zoom=100', fixed = TRUE)
  expect_match(css, '.ch-word-preview-stage .chasqui-pdf-viewer {flex:1 1 auto; min-height:0;}', fixed = TRUE)
})

test_that("Initial engine setup requires local user approval", {
  server <- .phase9_app_file("server.R")
  description <- readLines(system.file("DESCRIPTION", package = "chasqui"), warn = FALSE)
  expect_true(any(grepl("processx", description, fixed = TRUE)))
  expect_match(server, 'session$request$REMOTE_ADDR', fixed = TRUE)
  expect_match(server, 'observeEvent(input$ch_pdf_install_confirm', fixed = TRUE)
  expect_match(server, 'showModal(modalDialog(', fixed = TRUE)
  expect_match(server, 'TheDocumentFoundation.LibreOffice', fixed = TRUE)
  expect_match(server, 'processx::process$new(', fixed = TRUE)
  expect_match(server, 'pdf_install_process(proc)', fixed = TRUE)
  expect_match(server, 'soffice_path(path)', fixed = TRUE)
  expect_match(server, 'observeEvent(input$ch_pdf_check', fixed = TRUE)
  expect_false(grepl('download.file(', server, fixed = TRUE))
})

test_that("PDF conversion failure never silently switches to HTML", {
  server <- .phase9_app_file("server.R")
  js <- .phase9_app_file(file.path("www", "chasqui.js"))
  expect_match(server, 'list(error = conditionMessage(e))', fixed = TRUE)
  expect_match(server, 'session$sendCustomMessage("chasqui_preview_error"', fixed = TRUE)
  expect_false(grepl('updateRadioButtons(session, "modo_vista"', server, fixed = TRUE))
  expect_false(grepl('frame.removeAttribute(\'src\')', js, fixed = TRUE))
  expect_match(js, 'busy(false)', fixed = TRUE)
})

test_that("Template navbar spacing stays scoped to Word and Certificate", {
  css <- .phase9_app_file(file.path("www", "chasqui.css"))
  expect_match(css,
    'body.bslib-page-navbar:has(> .container-fluid > .tab-content > .tab-pane.active[data-value="template"]) > nav.navbar {',
    fixed = TRUE)
})

test_that("An invalid soffice option does not count as an installed program", {
  prior <- getOption("chasqui.soffice")
  on.exit(options(chasqui.soffice = prior), add = TRUE)
  nonexistent <- file.path(tempdir(), "missing-chasqui-soffice-executable-90771")
  options(chasqui.soffice = nonexistent)
  expect_false(identical(buscar_soffice(), nonexistent))
})
