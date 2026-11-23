# Quipu regression tests use the definitive API and contracts.

test_that("Google authentication helpers are bundled without interactive startup", {
  .expect_app_file("google_auth.R")
  .expect_module_contract("google_authentication")
})

test_that("The google local oauth controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("google_login_ui", ui, fixed = TRUE))
  expect_true(grepl("url", ui, fixed = TRUE))
})

test_that("The corresponding server modules are installed", {
  .expect_module_contract("google_authentication")
  .expect_module_contract("sheet_sources")
})
