# Quipu regression tests use the definitive API and contracts.

test_that("The background and editor shell have dedicated styles", {
  css <- .quipu_app_text("www", "quipu.css")
  expect_match(css, "body", fixed = TRUE)
  expect_match(css, "studio", fixed = TRUE)
})

test_that("The app background and height controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("qp_cert_upload", ui, fixed = TRUE))
  expect_true(grepl("studio_canvas_shell", ui, fixed = TRUE))
})
