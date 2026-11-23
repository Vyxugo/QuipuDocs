# Quipu regression tests use the definitive API and contracts.

test_that("PDF conversion refuses unsupported engines independently of installation", {
  expect_error(quipu::detect_pdf_engine("libreoffice"))
  expect_error(quipu::detect_pdf_engine("word"))
  expect_true(quipu::detect_pdf_engine("auto") %in% c("dxpdf", ""))
})
