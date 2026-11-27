# Quipu regression tests use the definitive API and contracts.

test_that("Google Sheets image indexing validates bridge configuration offline", {
  expect_error(QuipuDocs::read_sheets_cell_images("not-a-sheet", deployment_id = "", token_provider = NULL))
  expect_true(is.function(.quipu_internal(".sheets_bridge_call")))
})
