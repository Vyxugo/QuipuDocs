# Quipu regression tests use the definitive API and contracts.

test_that("Justified formatting persists across a certificate design round-trip", {
  item <- .quipu_element("A long title", alignment = "justify", x = 33)
  file <- tempfile(fileext = ".json")
  QuipuDocs::save_design(list(item), file)
  loaded <- QuipuDocs::read_design(file)[[1L]]
  expect_identical(loaded$alignment, "justify")
  expect_equal(loaded$x, 33)
})
