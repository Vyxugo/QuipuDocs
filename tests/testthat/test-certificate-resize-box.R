# Quipu regression tests use the definitive API and contracts.

test_that("Text box resizing updates frame geometry without moving other properties", {
  item <- .quipu_element("Text", x = 17, y = 26, size = 28)
  resize <- .quipu_internal(".studio_update_geometry")(
    list(kind = "resize", x = 17, y = 26, text_width = 35,
         text_height = 12, base_revision = 0L), item)
  updated <- .quipu_internal(".update_design_element")(
    list(item), item$id, resize, expected_revision = 0L)[[1L]]
  expect_equal(c(updated$text_width, updated$text_height), c(35, 12))
  expect_equal(c(updated$x, updated$y, updated$size), c(17, 26, 28))
})

test_that("The certificate resize box controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("el_ancho", ui, fixed = TRUE))
  expect_true(grepl("el_alto_texto", ui, fixed = TRUE))
})

test_that("The corresponding server modules are installed", {
  .expect_module_contract("certificate_formatting")
  .expect_module_contract("certificate_preview")
})
