# Fase 6 Entrega 9: coherencia visual sin quitar controles de exportación.

test_that("el visor y la aplicación respetan accesibilidad y movimiento reducido", {
  app <- system.file("app", package = "quipu")
  ui <- paste(readLines(file.path(app, "ui.R"), warn = FALSE), collapse = "\n")
  css <- paste(readLines(file.path(app, "www", "quipu.css"), warn = FALSE), collapse = "\n")
  for (texto in c("--qp-focus-visible:", ":focus-visible", "prefers-reduced-motion",
                  ".qp-pdfjs-toolbar", ".ch-studio-export.qp-export-v8")) {
    expect_match(css, texto, fixed = TRUE)
  }
  visor <- paste(readLines(file.path(app, "modulos", "servidor", "configuracion_pdf.R"),
                           warn = FALSE), collapse = "\n")
  for (id in c('id = "chasqui_pdfjs_shell"', 'id = "chasqui_pdf_viewer"'))
    expect_match(visor, id, fixed = TRUE)
  for (id in c('id = "studio_canvas"', 'id = "ch_studio_export_card"'))
    expect_match(ui, id, fixed = TRUE)
})
