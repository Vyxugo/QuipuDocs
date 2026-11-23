# Quipu regression tests use the definitive API and contracts.

test_that("Text alignment is independent of the bounding box location", {
  item <- .quipu_element("Label", x = 27, y = 61, alignment = "left")
  change <- .quipu_internal(".studio_safe_formatting")(item, "alignment", "center")
  updated <- .quipu_internal(".update_design_element")(
    list(item), item$id, change, expected_revision = 0L)[[1L]]
  expect_equal(c(updated$x, updated$y), c(27, 61))
  expect_identical(updated$alignment, "center")
})

test_that("The certificate selection format export controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("el_sel", ui, fixed = TRUE))
  expect_true(grepl("studio_formatbar", ui, fixed = TRUE))
})

test_that("The corresponding server modules are installed", {
  .expect_module_contract("certificate_formatting")
  .expect_module_contract("certificate_objects")
})
