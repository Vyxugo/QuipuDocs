# Quipu regression tests use the definitive API and contracts.

test_that("Data views expose independent scrolling controls", {
  .expect_module_contract("data_preview")
  .expect_app_file("www", "quipu-data.js")
  expect_true(grepl("overflow", .quipu_app_text("www", "quipu.css"), fixed = TRUE))
})

test_that("The data panel scrolling controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("tabla", ui, fixed = TRUE))
  expect_true(grepl("tabla_manual", ui, fixed = TRUE))
})
