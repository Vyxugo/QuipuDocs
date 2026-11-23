# Quipu regression tests use the definitive API and contracts.

test_that("Shiny server module group 2 is installed at its definitive location", {
  .expect_module_contract("sheet_sources")
  .expect_module_contract("data_import")
  .expect_module_contract("data_preview")
  .expect_module_contract("manual_data")
})
