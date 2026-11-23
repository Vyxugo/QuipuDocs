test_that("Delayed position events cannot overwrite a newer certificate revision", {
  item <- .quipu_element("Name", x = 10, y = 20)
  move <- .quipu_internal(".studio_update_geometry")(
    list(kind = "move", x = 35, y = 40, base_revision = 0L), item)
  current <- .quipu_internal(".update_design_element")(
    list(item), item$id, move, expected_revision = 0L)[[1L]]
  stale <- .quipu_internal(".studio_update_geometry")(
    list(kind = "move", x = 10, y = 20, base_revision = 0L), current)
  expect_null(stale)
  expect_error(.quipu_internal(".update_design_element")(
    list(current), current$id, list(x = 12), expected_revision = 0L))
  expect_equal(c(current$x, current$y), c(35, 40))
})

test_that("A fresh position change commits once and does not mutate other fields", {
  old <- .quipu_element("Name", x = 7, y = 14, size = 27)
  geometry <- .quipu_internal(".studio_update_geometry")(
    list(kind = "move", x = 51.5, y = 52.5, base_revision = 0L), old)
  updated <- .quipu_internal(".update_design_element")(
    list(old), old$id, geometry, expected_revision = 0L)[[1L]]
  expect_equal(c(updated$x, updated$y), c(51.5, 52.5))
  expect_equal(updated$size, 27)
  expect_identical(updated$revision, 1L)
})

test_that("Invalid or stale resizing actions are rejected without changing the model", {
  current <- .quipu_element("Name", x = 16, y = 22)
  geometry <- .quipu_internal(".studio_update_geometry")
  expect_null(geometry(list(kind = "move", x = -10, y = 200), current))
  expect_null(geometry(list(kind = "resize", x = 16, y = 22,
                            text_width = 105, text_height = 10), current))
  expect_equal(c(current$x, current$y), c(16, 22))
})

test_that("Alignment changes do not update the text bounding box", {
  item <- .quipu_element("Name", x = 21, y = 46,
                          text_width = 33, text_height = 12)
  change <- .quipu_internal(".studio_safe_formatting")(item, "alignment", "right")
  updated <- .quipu_internal(".update_design_element")(
    list(item), item$id, change, expected_revision = 0L)[[1L]]
  expect_equal(c(updated$x, updated$y), c(21, 46))
  expect_equal(c(updated$text_width, updated$text_height), c(33, 12))
})
