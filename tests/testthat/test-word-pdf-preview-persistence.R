# Quipu regression tests use the definitive API and contracts.

test_that("The PDF viewer maintains a sequence to reject stale asynchronous requests", {
  js <- .quipu_app_text("www", "quipu-pdf.js")
  expect_match(js, "seq:", fixed = TRUE)
  expect_match(js, "quipu_preview_load", fixed = TRUE)
  expect_match(js, "quipu_preview_error", fixed = TRUE)
})

test_that("The word pdf preview persistence controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("vista_ui", ui, fixed = TRUE))
  expect_true(grepl("qp_pdf_test", ui, fixed = TRUE))
})
