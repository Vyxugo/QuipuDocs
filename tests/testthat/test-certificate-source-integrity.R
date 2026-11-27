# Quipu regression tests use the definitive API and contracts.

test_that("Explicit mappings preserve column selection even after normalization", {
  fields <- c("nombre", "cargo")
  columns <- c("Nombre", "Cargo")
  result <- QuipuDocs::auto_map_fields(fields, columns)
  expect_equal(unname(result), columns)
})
