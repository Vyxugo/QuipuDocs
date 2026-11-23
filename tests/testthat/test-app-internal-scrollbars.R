# Quipu regression tests use the definitive API and contracts.

test_that("Editor and document panels expose scrolling style hooks", {
  css <- .quipu_app_text("www", "quipu.css")
  expect_match(css, "scroll", fixed = TRUE)
  expect_match(css, "studio", fixed = TRUE)
})

test_that("The app internal scrollbars controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("studio_sidebar", ui, fixed = TRUE))
  expect_true(grepl("studio_canvas", ui, fixed = TRUE))
})
