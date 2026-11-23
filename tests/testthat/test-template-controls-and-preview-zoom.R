# Quipu regression tests use the definitive API and contracts.

test_that("Word and certificate previews retain separate JavaScript implementations", {
  .expect_app_file("www", "quipu-templates.js")
  .expect_app_file("www", "quipu-pdf.js")
  .expect_app_file("www", "quipu-studio.js")
})

test_that("The template controls and preview zoom controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("studio_zoom_in", ui, fixed = TRUE))
  expect_true(grepl("studio_zoom_out", ui, fixed = TRUE))
})
