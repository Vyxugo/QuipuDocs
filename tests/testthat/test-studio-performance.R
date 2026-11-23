# Quipu regression tests use the definitive API and contracts.

test_that("Studio rendering uses stable element IDs and revisions", {
  item <- .quipu_element("Static text")
  render <- .quipu_internal(".studio_render_element")(
    item, values = list(), canvas_width = 1000L, canvas_height = 700L)
  expect_identical(render$id, item$id)
  expect_identical(render$revision, item$revision)
})
