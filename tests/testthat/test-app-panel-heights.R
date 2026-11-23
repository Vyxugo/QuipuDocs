# Quipu regression tests use the definitive API and contracts.

test_that("The application retains responsive panel layout definitions", {
  css <- .quipu_app_text("www", "quipu.css")
  expect_true(grepl("height", css, fixed = TRUE))
  expect_true(grepl("overflow", css, fixed = TRUE))
})

test_that("The app panel heights controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("studio_canvas", ui, fixed = TRUE))
  expect_true(grepl("studio_sidebar", ui, fixed = TRUE))
})
