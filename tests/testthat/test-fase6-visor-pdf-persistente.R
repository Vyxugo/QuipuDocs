# Regression checks for the Word PDF viewer introduced before Fase 6 Entrega 9.
# Functional browser tests use dev/qa_fase6_visor_pdf_smoke.py (Playwright).

test_that("Word PDF preview has a persistent canvas and original-browser fallback", {
  app <- system.file("app", package = "quipu")
  expect_true(nzchar(app))
  js <- readLines(file.path(app, "www", "quipu-pdf.js"), warn = FALSE)
  ui <- readLines(file.path(app, "modulos", "servidor", "configuracion_pdf.R"), warn = FALSE)
  layout <- readLines(file.path(app, "ui.R"), warn = FALSE)
  expect_true(any(grepl("pdfjs/pdf.mjs", js, fixed = TRUE)))
  expect_true(any(grepl("chasqui_preview_load", js, fixed = TRUE)))
  expect_true(any(grepl("capturePosition", js, fixed = TRUE)))
  expect_true(any(grepl("restorePosition", js, fixed = TRUE)))
  expect_true(any(grepl("replaceChildren(fragment)", js, fixed = TRUE)))
  expect_true(any(grepl("chasqui_pdfjs_shell", ui, fixed = TRUE)))
  expect_true(any(grepl("chasqui_pdf_viewer", ui, fixed = TRUE)))
  expect_true(any(grepl("quipu-pdf.js", layout, fixed = TRUE)))
})
