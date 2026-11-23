# Quipu regression tests use the definitive API and contracts.

test_that("Shiny server module group 4 is installed at its definitive location", {
  .expect_module_contract("mapping_values")
  .expect_module_contract("document_settings")
  .expect_module_contract("certificate_formatting")
  .expect_module_contract("certificate_objects")
})
