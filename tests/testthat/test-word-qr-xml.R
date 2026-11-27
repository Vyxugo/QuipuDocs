test_that("white Word QR uses valid DrawingML color attributes", {
  template <- test_path("fixtures", "word_qr_shape.docx")
  output <- tempfile(fileext = ".docx")
  directory <- tempfile("quipu_qr_xml_")
  dir.create(directory)
  on.exit(unlink(c(output, directory), recursive = TRUE, force = TRUE), add = TRUE)

  fill_docx_template(template, list(qr_enlace = "https://example.org"),
    output, qr_background = "white", qr_border = "match")
  utils::unzip(output, exdir = directory)
  xml <- xml2::read_xml(file.path(directory, "word", "document.xml"))
  ns <- getFromNamespace(".ns_qr", "QuipuDocs")
  colors <- xml2::xml_find_all(xml, "//a:srgbClr", ns)

  expect_gt(length(colors), 0L)
  expect_true(all(!is.na(xml2::xml_attr(colors, "val"))))
  expect_true(all(is.na(xml2::xml_attr(colors, "value"))))
})

test_that("Word QR paragraph alignment uses the w:val attribute", {
  template <- test_path("fixtures", "word_qr_shape.docx")
  output <- tempfile(fileext = ".docx")
  directory <- tempfile("quipu_qr_xml_")
  dir.create(directory)
  on.exit(unlink(c(output, directory), recursive = TRUE, force = TRUE), add = TRUE)

  fill_docx_template(template, list(qr_enlace = "https://example.org"),
    output, qr_background = "transparent", qr_border = "template")
  utils::unzip(output, exdir = directory)
  xml <- xml2::read_xml(file.path(directory, "word", "document.xml"))
  ns <- getFromNamespace(".ns_qr", "QuipuDocs")
  alignments <- xml2::xml_find_all(xml, "//wps:wsp//w:jc", ns)

  expect_gt(length(alignments), 0L)
  values <- vapply(alignments, as.character, character(1))
  expect_true(all(grepl('w:val="center"', values, fixed = TRUE)))
  expect_false(any(grepl('w:value=', values, fixed = TRUE)))
})

test_that("default white Word QR converts to PDF with dxpdf", {
  if (!isTRUE(QuipuDocs:::.is_dxpdf_available())) skip("dxpdf unavailable")
  template <- test_path("fixtures", "word_qr_shape.docx")
  output <- tempfile(fileext = ".docx")
  destination <- tempfile("quipu_qr_pdf_")
  dir.create(destination)
  on.exit(unlink(c(output, destination), recursive = TRUE, force = TRUE), add = TRUE)

  fill_docx_template(template, list(qr_enlace = "https://example.org"),
    output, qr_background = "white", qr_border = "match")
  QuipuDocs:::.prepare_docx_pdf_shapes(output)
  result <- QuipuDocs:::.convert_docx_with_dxpdf(
    output, destination, timeout_seconds = 30)

  expect_true(
    length(result$outputs) == 1L,
    info = paste(c("Expected one PDF from dxpdf.", result$log), collapse = "\n")
  )
  if (length(result$outputs)) {
    expect_true(file.exists(result$outputs[[1L]]))
  }
})
