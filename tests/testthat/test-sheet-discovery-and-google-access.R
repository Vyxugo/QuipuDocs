# Quipu regression tests use the definitive API and contracts.

test_that("Sheet URL parsing rejects malformed references without reaching Google", {
  parse_id <- .quipu_internal(".sheets_spreadsheet_id")
  expect_error(parse_id("https://example.org/other"))
  .expect_module_contract("sheet_sources")
  .expect_module_contract("google_authentication")
})

test_that("The sheet discovery and google access controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("url", ui, fixed = TRUE))
  expect_true(grepl("hojas_selector_ui", ui, fixed = TRUE))
})
