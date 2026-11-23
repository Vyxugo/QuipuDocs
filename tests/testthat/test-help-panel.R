# Quipu regression tests use the definitive API and contracts.

test_that("Shiny UI retains accessible help content and translated static labels", {
  ui <- .quipu_app_text("ui.R")
  expect_match(ui, "data-quipu-i18n", fixed = TRUE)
  expect_true(grepl("help", ui, ignore.case = TRUE))
})

test_that("The help panel controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("nav", ui, fixed = TRUE))
  expect_true(grepl("resumen_gen", ui, fixed = TRUE))
})
