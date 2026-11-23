# Quipu regression tests use the definitive API and contracts.

test_that("Shiny server module group 5 is installed at its definitive location", {
  .expect_module_contract("certificate_preview")
  .expect_module_contract("preview_values")
  .expect_module_contract("pdf_preview")
  .expect_module_contract("document_generation")
  .expect_module_contract("individual_downloads")
})
