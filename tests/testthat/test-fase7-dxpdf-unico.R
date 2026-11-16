# Fase 7: la eliminación de motores obsoletos es deliberada y verificable.

.leer_fase7 <- function(...) {
  app <- system.file("app", package = "quipu")
  paste(readLines(file.path(app, ...), warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("los motores heredados no pueden ejecutar Word COM ni LibreOffice", {
  cuerpo <- paste(readLines(system.file("DESCRIPTION", package = "quipu"), warn = FALSE), collapse = " ")
  expect_true(grepl("processx", cuerpo, fixed = TRUE))
  expect_identical(buscar_soffice(), "")
  expect_identical(detectar_motor_pdf("word", permitir_word = TRUE), "")
  expect_identical(detectar_motor_pdf("libreoffice"), "")
  expect_true(detectar_motor_pdf("dxpdf") %in% c("", "dxpdf"))
  expect_error(docx_a_pdf("missing.docx", tempdir(), motor = "libreoffice"), "retirado")
  expect_error(docx_a_pdf("missing.docx", tempdir(), motor = "word"), "retirado")
})

test_that("la configuración Shiny solo expone dxpdf", {
  config <- .leer_fase7("modulos", "servidor", "configuracion_pdf.R")
  ui <- .leer_fase7("ui.R")
  expect_true(grepl('actionButton("ch_pdf_check", "Detect dxpdf"', ui, fixed = TRUE))
  expect_true(grepl('actionButton("ch_pdf_test", "Test dxpdf"', ui, fixed = TRUE))
  expect_true(grepl('detectar_motor_pdf("dxpdf")', config, fixed = TRUE))
  for (old in c('ch_pdf_install_confirm', 'ch_pdf_motor', 'ch_pdf_soffice')) {
    expect_false(grepl(old, config, fixed = TRUE))
    expect_false(grepl(old, ui, fixed = TRUE))
  }
  expect_false(grepl('TheDocumentFoundation.LibreOffice', config, fixed = TRUE))
})

test_that("la documentación se alinea con el motor actual", {
  metodo <- paste(deparse(body(docx_a_pdf)), collapse = "\n")
  expect_true(grepl(".ch_dxpdf_convertir", metodo, fixed = TRUE))
})
