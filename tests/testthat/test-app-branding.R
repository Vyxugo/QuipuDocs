# Quipu regression tests use the definitive API and contracts.

test_that("The packaged visual identity includes the Quipu logo", {
  .expect_app_file("www", "quipu.png")
  expect_gt(file.info(.quipu_app_file("www", "quipu.png"))$size, 100)
})

test_that("The app branding controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("nav", ui, fixed = TRUE))
  expect_true(grepl("studio_formatbar", ui, fixed = TRUE))
})
