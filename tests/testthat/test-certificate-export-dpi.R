# Quipu regression tests use the definitive API and contracts.

test_that("Certificate DPI validation rejects unsupported raster resolutions", {
  validate <- .quipu_internal(".validate_certificate_dpi")
  expect_error(validate(0))
  expect_error(validate(1201))
  expect_no_error(validate(300))
})

test_that("The certificate export dpi controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("certificado_dpi", ui, fixed = TRUE))
  expect_true(grepl("generar", ui, fixed = TRUE))
})

test_that("The corresponding server modules are installed", {
  .expect_module_contract("document_generation")
  .expect_module_contract("certificate_preview")
})
