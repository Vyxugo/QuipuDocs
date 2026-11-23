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
