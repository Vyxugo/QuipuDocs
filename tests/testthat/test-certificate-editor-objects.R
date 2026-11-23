# Quipu regression tests use the definitive API and contracts.

test_that("Editing a certificate object increments only its own revision", {
  item <- .quipu_element("Name", x = 20, y = 30)
  updated <- .quipu_internal(".update_design_element")(
    list(item), item$id, list(x = 45), expected_revision = 0L)
  expect_equal(updated[[1L]]$x, 45)
  expect_equal(updated[[1L]]$y, 30)
  expect_identical(updated[[1L]]$revision, 1L)
})

test_that("Duplicate and remove operations preserve stable unrelated IDs", {
  original <- .quipu_element("First")
  other <- .quipu_element("Second")
  duplicated <- .quipu_internal(".duplicate_design_element")(
    list(original, other), original$id)
  expect_equal(length(duplicated), 3L)
  expect_false(identical(duplicated[[1L]]$id, duplicated[[2L]]$id))
  expect_identical(duplicated[[3L]]$id, other$id)
  remaining <- .quipu_internal(".remove_design_element")(
    duplicated, duplicated[[2L]]$id)
  expect_equal(length(remaining), 2L)
})

test_that("The certificate editor objects controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("el_duplicate", ui, fixed = TRUE))
  expect_true(grepl("el_del", ui, fixed = TRUE))
})
