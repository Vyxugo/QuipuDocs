# Quipu regression tests use the definitive API and contracts.

test_that("Mapped table rows retain the source record and manual overrides", {
  records <- data.frame(Name = c("Ana", "Luis"))
  mapping <- list(name = list(origin = "column", value = "Name"),
                  position = list(origin = "manual", value = "Editor"))
  result <- QuipuDocs::apply_field_mapping(records, c("name", "position"), mapping)
  expect_identical(as.character(result$name), c("Ana", "Luis"))
  expect_identical(as.character(result$position), c("Editor", "Editor"))
})
