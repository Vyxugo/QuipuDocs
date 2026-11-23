test_that("A certificate object can be copied with a client ID", {
  item <- .quipu_element("Original", x = 20, y = 30)
  copy <- .quipu_internal(".duplicate_design_element")(
    list(item), item$id, new_id = "client_copy")
  expect_length(copy, 2L)
  expect_identical(copy[[1L]]$id, item$id)
  expect_identical(copy[[2L]]$id, "client_copy")
  expect_identical(copy[[2L]]$revision, 0L)
  expect_equal(c(copy[[2L]]$x, copy[[2L]]$y), c(22, 32))
  expect_error(.quipu_internal(".duplicate_design_element")(
    copy, item$id, new_id = "client_copy"))
  expect_error(.quipu_internal(".duplicate_design_element")(
    copy, item$id, new_id = "invalid id"))
})

test_that("Removing a copied object retains the original", {
  item <- .quipu_element("Original")
  copy <- .quipu_internal(".duplicate_design_element")(
    list(item), item$id, new_id = "client_copy")
  remaining <- .quipu_internal(".remove_design_element")(
    copy, "client_copy")
  expect_length(remaining, 1L)
  expect_identical(remaining[[1L]]$id, item$id)
})
