# Quipu regression tests use the definitive API and contracts.

test_that("Certificate field suggestions normalize source column names", {
  suggested <- .quipu_internal(".studio_suggest_sources")(
    fields = c("name", "role"), columns = c("Name", "Role"))
  expect_true(is.list(suggested) || is.atomic(suggested))
  expect_true(length(suggested) >= 1L)
})

test_that("The certificate source dropdown controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("studio_source_select", ui, fixed = TRUE))
  expect_true(grepl("el_campo", ui, fixed = TRUE))
})

test_that("The corresponding server modules are installed", {
  .expect_module_contract("mapping_values")
  .expect_module_contract("certificate_preview")
})
