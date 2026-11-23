# Quipu regression tests use the definitive API and contracts.

test_that("Studio move geometry changes position without changing font size", {
  item <- .quipu_element("Name", x = 18, y = 36, size = 24)
  move <- .quipu_internal(".studio_update_geometry")(
    list(kind = "move", x = 53.125, y = 48.375, base_revision = 0L), item)
  expect_equal(move, list(x = 53.125, y = 48.375))
  expect_equal(item$size, 24)
})

test_that("The certificate studio controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("studio_canvas", ui, fixed = TRUE))
  expect_true(grepl("studio_zoom_100", ui, fixed = TRUE))
})

test_that("The corresponding server modules are installed", {
  .expect_module_contract("certificate_objects")
  .expect_module_contract("certificate_preview")
})
