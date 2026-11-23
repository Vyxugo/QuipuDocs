# Quipu regression tests use the definitive API and contracts.

test_that("Inline text appearance never changes element position", {
  item <- .quipu_element("Text", x = 42, y = 18)
  style <- .quipu_internal(".studio_safe_formatting")(item, "bold", TRUE)
  updated <- .quipu_internal(".update_design_element")(
    list(item), item$id, style, expected_revision = 0L)[[1L]]
  expect_true(updated$bold)
  expect_equal(c(updated$x, updated$y), c(42, 18))
})
