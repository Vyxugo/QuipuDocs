# Quipu regression tests use the definitive API and contracts.

test_that("Styles and the Shiny interface are bundled together", {
  .expect_app_file("www", "quipu.css")
  .expect_app_file("ui.R")
  expect_match(.quipu_app_text("www", "quipu.css"), "@media", fixed = TRUE)
})

test_that("The app theme and responsive layout controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("studio_sidebar", ui, fixed = TRUE))
  expect_true(grepl("qp_word_sidebar_splitter", ui, fixed = TRUE))
})
