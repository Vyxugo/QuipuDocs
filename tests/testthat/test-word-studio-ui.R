# Quipu regression tests use the definitive API and contracts.

test_that("Word UI keeps a private PDF preview and dedicated controls", {
  .expect_app_file("www", "quipu-pdf.js")
  .expect_module_contract("pdf_preview")
  .expect_module_contract("word_qr_options")
  .expect_app_file("www", "quipu-ui-i18n.js")
})

test_that("The word studio ui controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("word_qr_options", ui, fixed = TRUE))
  expect_true(grepl("qp_pdf_engine_status", ui, fixed = TRUE))
})

test_that("The corresponding server modules are installed", {
  .expect_module_contract("document_generation")
  .expect_module_contract("pdf_preview")
})


test_that("Word export button is concise and localized in both languages", {
  ui <- .quipu_app_text("ui.R")
  button_start <- regexpr('id = "qp_word_export_jump"', ui, fixed = TRUE)[[1L]]
  expect_gt(button_start, 0L)
  button <- substr(ui, button_start, button_start + 250L)
  expect_true(grepl('icon("download"), " Export"', button, fixed = TRUE))
  expect_false(grepl("Export options", button, fixed = TRUE))

  en <- jsonlite::fromJSON(.quipu_app_file("i18n", "en.json"))
  es <- jsonlite::fromJSON(.quipu_app_file("i18n", "es.json"))
  expect_identical(trimws(en[["ui.static.export_options"]]), "Export")
  expect_identical(trimws(es[["ui.static.export_options"]]), "Exportar")

  # The static-UI translator maps literal English labels to catalogue keys.
  # Both Word and Certificate use " Export", so the first key must be
  # translated to the same value in both languages.
  en_static <- en[startsWith(names(en), "ui.static.")]
  first_export_key <- names(en_static)[which(unlist(en_static) == " Export")][1L]
  expect_identical(first_export_key, "ui.static.export_options")

  # The static-UI translator uses the literal English text as its lookup.
  help_key <- "ui.static.review_a_sample_row_open_export_options_choose_output"
  expect_true(grepl(en[[help_key]], ui, fixed = TRUE))
  expect_true(grepl("Selecciona Exportar", es[[help_key]], fixed = TRUE))
})

test_that("PDF engine status reports detection without claiming a Python type", {
  en <- jsonlite::fromJSON(.quipu_app_file("i18n", "en.json"))
  es <- jsonlite::fromJSON(.quipu_app_file("i18n", "es.json"))
  expect_match(en[["ui.pdf.ready"]], "dxpdf", fixed = TRUE)
  expect_match(es[["ui.pdf.ready"]], "dxpdf", fixed = TRUE)
  expect_false(grepl("local Python", en[["ui.pdf.ready"]], fixed = TRUE))
  expect_false(grepl("Python local", es[["ui.pdf.ready"]], fixed = TRUE))
})
