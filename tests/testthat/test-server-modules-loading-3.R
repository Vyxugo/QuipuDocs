# Quipu regression tests use the definitive API and contracts.

test_that("Shiny server module group 3 is installed at its definitive location", {
  .expect_module_contract("template_upload")
  .expect_module_contract("template_fields")
  .expect_module_contract("field_rendering")
  .expect_module_contract("mapping_ui")
})
