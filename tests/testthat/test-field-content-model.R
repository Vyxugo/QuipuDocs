# Quipu regression tests use the definitive API and contracts.

test_that("Field render types normalize bilingual labels and reject unsupported formats", {
  normalize <- .quipu_internal("normalize_render_type")
  expect_identical(normalize("texto"), "text")
  expect_identical(normalize("imagen"), "image")
  expect_identical(normalize("qr"), "qr")
  expect_error(normalize("video"))
})
