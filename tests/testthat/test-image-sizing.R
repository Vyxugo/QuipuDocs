# Quipu regression tests use the definitive API and contracts.

test_that("Image dimensions parser does not accept corrupted binary content", {
  file <- tempfile(fileext = ".png")
  writeBin(as.raw(c(1, 2, 3, 4)), file)
  detect <- .quipu_internal(".detect_image_dimensions")
  expect_error(detect(file, "image/png"))
})
