# Quipu regression tests use the definitive API and contracts.

test_that("Data and certificate tools retain independent panel components", {
  .expect_module_contract("data_preview")
  .expect_module_contract("certificate_preview")
  .expect_app_file("www", "quipu-studio.js")
})

test_that("The data table and studio alignment controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("tabla", ui, fixed = TRUE))
  expect_true(grepl("studio_canvas", ui, fixed = TRUE))
})
