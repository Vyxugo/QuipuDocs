# Quipu regression tests use the definitive API and contracts.

test_that("The data import and manual entry modules are available", {
  .expect_module_contract("data_import")
  .expect_module_contract("manual_data")
  .expect_app_file("www", "quipu-data.js")
})

test_that("The data import interface controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("origen", ui, fixed = TRUE))
  expect_true(grepl("archivo", ui, fixed = TRUE))
  expect_true(grepl("cargar", ui, fixed = TRUE))
})

test_that("The corresponding server modules are installed", {
  .expect_module_contract("data_import")
  .expect_module_contract("data_preview")
})


test_that("Data previews and sheet selectors render on first upload", {
  sheets <- .quipu_app_text("modules", "server", "sheet_sources.R")
  preview <- .quipu_app_text("modules", "server", "data_preview.R")
  expect_true(grepl(
    'outputOptions(output, "hojas_selector_ui", suspendWhenHidden = FALSE)',
    sheets, fixed = TRUE))
  expect_true(grepl(
    'outputOptions(output, "tabla", suspendWhenHidden = FALSE)',
    preview, fixed = TRUE))
})
