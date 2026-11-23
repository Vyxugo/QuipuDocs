# Quipu regression tests use the definitive API and contracts.

test_that("Browser assets include accessible labels and reduced motion support", {
  .expect_app_file("www", "quipu-ui-i18n.js")
  expect_match(.quipu_app_text("www", "quipu.css"), "prefers-reduced-motion", fixed = TRUE)
})

test_that("The app accessibility controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("language", ui, fixed = TRUE))
  expect_true(grepl("studio_formatbar", ui, fixed = TRUE))
})
