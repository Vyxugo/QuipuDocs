# Quipu regression tests use the definitive API and contracts.

test_that("Sheets import retains URL-only input mode without OAuth side effects", {
  expect_error(QuipuDocs::read_data("ftp://example.org/file"))
  .expect_module_contract("sheet_sources")
})
