# Quipu regression tests use the definitive API and contracts.

test_that("Data import and preview load through the same Shiny server module registry", {
  .expect_module_contract("data_import")
  .expect_module_contract("data_preview")
  .expect_app_file("www", "quipu-data.js")
})

test_that("The data import ui controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("tabla", ui, fixed = TRUE))
  expect_true(grepl("continuar_datos", ui, fixed = TRUE))
})
