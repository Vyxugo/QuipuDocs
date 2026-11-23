# Quipu regression tests use the definitive API and contracts.

test_that("All frontend resources use the Quipu prefix and English icon directory", {
  .expect_app_file("www", "quipu.js")
  .expect_app_file("www", "icons", "qr-code.svg")
  expect_false(dir.exists(file.path(.quipu_app_file("www"), "iconos")))
})

test_that("The web assets identity controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("studio_canvas", ui, fixed = TRUE))
  expect_true(grepl("studio_zoom_fit", ui, fixed = TRUE))
})
