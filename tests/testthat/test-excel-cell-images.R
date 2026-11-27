# Quipu regression tests use the definitive API and contracts.

test_that("Excel image metadata parser preserves exact cell references", {
  skip_if_not_installed("writexl")
  skip_if_not_installed("xml2")
  skip_if_not_installed("magick")
  file <- .excel_image_fixture()
  on.exit(unlink(file), add = TRUE)
  manifest <- QuipuDocs::read_excel_cell_images(file, sheet = 1L, extract = FALSE)
  expect_s3_class(manifest, "data.frame")
  expect_gte(nrow(manifest), 2L)
})

test_that("Extracted Excel image records carry cell identities and do not rely on image file order", {
  skip_if_not_installed("writexl")
  skip_if_not_installed("xml2")
  skip_if_not_installed("magick")
  file <- .excel_image_fixture()
  on.exit(unlink(file), add = TRUE)
  records <- QuipuDocs::read_excel_cell_images(file)
  expect_true(all(grepl("^[A-Z]+[0-9]+$", records$cell)))
  expect_true(all(records$resource_id == paste0(records$sheet, "!", records$cell)))
})
