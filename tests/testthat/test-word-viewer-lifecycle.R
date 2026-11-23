# Quipu regression tests use the definitive API and contracts.

test_that("Word PDF messages use stable Quipu event names", {
  js <- .quipu_app_text("www", "quipu-pdf.js")
  expect_match(js, "quipu_preview_load", fixed = TRUE)
  expect_match(js, "quipu_preview_error", fixed = TRUE)
})

test_that("The word viewer lifecycle controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("fila_prev_word", ui, fixed = TRUE))
  expect_true(grepl("pie_vista_word", ui, fixed = TRUE))
})

test_that("The corresponding server modules are installed", {
  .expect_module_contract("pdf_preview")
  .expect_module_contract("preview_values")
})
