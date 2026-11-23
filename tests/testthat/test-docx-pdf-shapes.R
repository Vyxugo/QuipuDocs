# Quipu regression tests use the definitive API and contracts.

test_that("Word shape fixture remains a readable DOCX with document relationships", {
  file <- test_path("fixtures", "word_qr_shape.docx")
  expect_true(file.exists(file))
  archive <- utils::unzip(file, list = TRUE)$Name
  expect_true("word/document.xml" %in% archive)
  expect_true("[Content_Types].xml" %in% archive)
})
