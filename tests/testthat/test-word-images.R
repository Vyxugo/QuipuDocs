# Quipu regression tests use the definitive API and contracts.

test_that("Word image insertion rejects invalid dimensions before changing files", {
  validate <- .quipu_internal(".validate_word_dimensions")
  expect_error(validate(-1, "portrait"))
  expect_error(validate(0, "portrait"))
})

test_that("The word images controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("up_docx", ui, fixed = TRUE))
  expect_true(grepl("el_image_width", ui, fixed = TRUE))
})

test_that("The corresponding server modules are installed", {
  .expect_module_contract("field_rendering")
  .expect_module_contract("document_generation")
})
