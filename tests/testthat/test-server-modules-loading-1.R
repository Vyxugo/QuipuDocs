# Quipu regression tests use the definitive API and contracts.

test_that("Shiny server module group 1 is installed at its definitive location", {
  .expect_module_contract("session_files")
  .expect_module_contract("session_helpers")
  .expect_module_contract("google_authentication")
})
