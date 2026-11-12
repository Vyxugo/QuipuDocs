# Phase 9: Word UI and preview must retain the tested generation pipeline.
# These tests are static on purpose: no browser, LibreOffice or Google needed.

.phase9_app_file <- function(path) {
  filename <- system.file("app", path, package = "chasqui")
  stopifnot(nzchar(filename))
  paste(readLines(filename, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("Word Studio retains its existing Shiny bindings and certificate isolation", {
  ui <- .phase9_app_file("ui.R")
  for (id in c("up_docx", "usar_oficio", "mapeo", "fila_prev_word",
               "modo_vista_ui", "vista_ui", "pie_vista_word", "up_config",
               "dl_config", "acc_campos", "ed_campo", "ed_renombrar",
               "ed_quitar", "ag_agregar", "ch_studio_export_card",
               "formatos", "generar", "dl_zip", "dl_uno", "studio_canvas_shell")) {
    expect_true(grepl(paste0('"', id, '"'), ui, fixed = TRUE),
                info = paste("Missing Word/certificate control:", id))
  }
  expect_match(ui, 'class = "ch-word-workspace"', fixed = TRUE)
  expect_match(ui, 'id = "ch_word_fields"', fixed = TRUE)
  expect_match(ui, 'id = "ch_word_export_jump"', fixed = TRUE)
  expect_match(ui, 'id = "ch_word_fields_jump"', fixed = TRUE)
  expect_match(ui, 'col_widths = c(4, 8)', fixed = TRUE)
  expect_match(ui, 'uiOutput("word_qr_options")', fixed = TRUE)
  expect_match(ui, 'uiOutput("estado_lo")', fixed = TRUE)
})

test_that("Word preview prefers local PDF when available and warns about browser fidelity", {
  server <- .phase9_app_file("server.R")
  expect_match(server, 'if (hay_lo) c("PDF (layout check)" = "pdf")', fixed = TRUE)
  expect_match(server, 'if (hay_visual) c("Browser (approximate)" = "visual")', fixed = TRUE)
  expect_match(server, 'if (hay_lo) "pdf" else if (hay_visual) "visual"', fixed = TRUE)
  expect_match(server, 'Pictures, QR codes and text boxes can move', fixed = TRUE)
  expect_match(server, '"Text only" = "rapida"', fixed = TRUE)
  expect_match(server, 'rellenar_docx(a$tpl, a$v, candidate', fixed = TRUE)
  expect_match(server, '"Cache-Control" = "no-store"', fixed = TRUE)
  expect_match(server, 'session$registerDataObj(', fixed = TRUE)
  expect_match(server, 'output$word_qr_options <- renderUI', fixed = TRUE)
  expect_match(server, '"QR size & appearance", uiOutput("qr_cm_ui")', fixed = TRUE)
  expect_match(server, '"qr_cm", "QR size outside shapes (cm)"', fixed = TRUE)
})

test_that("Browser preview isolates asynchronous render and offers fit width", {
  js <- .phase9_app_file(file.path("www", "chasqui.js"))
  expect_match(js, "const staging = document.createElement('div');", fixed = TRUE)
  expect_match(js, 'window.docx.renderAsync(data, staging', fixed = TRUE)
  expect_match(js, 'if (current !== generation) return;', fixed = TRUE)
  expect_match(js, 'viewer.replaceChildren(...Array.from(staging.childNodes))', fixed = TRUE)
  expect_match(js, "#chasqui_zoom_fit", fixed = TRUE)
  expect_match(js, "#ch_word_export_jump", fixed = TRUE)
})

test_that("Word CSS remains scoped instead of changing certificate canvas sizing", {
  css <- .phase9_app_file(file.path("www", "chasqui.css"))
  expect_match(css, '.ch-word-sidebar {', fixed = TRUE)
  expect_match(css, '.ch-word-preview-stage .chasqui-docx-viewer', fixed = TRUE)
  expect_match(css, '@media(max-width:700px)', fixed = TRUE)
  expect_match(css, '.ch-word-quick-actions', fixed = TRUE)
})
