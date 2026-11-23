# Quipu regression tests use the definitive API and contracts.

test_that("Certificate property and object modules are installed together", {
  .expect_module_contract("certificate_formatting")
  .expect_module_contract("certificate_objects")
  .expect_app_file("www", "quipu-studio.js")
})

test_that("The certificate toolbar layout controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("studio_formatbar", ui, fixed = TRUE))
  expect_true(grepl("studio_font_size", ui, fixed = TRUE))
})
