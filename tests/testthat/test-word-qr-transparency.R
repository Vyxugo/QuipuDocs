test_that("transparent Word QR removes DrawingML and VML shape backgrounds", {
  template <- test_path("fixtures", "word_qr_shape.docx")
  output <- tempfile(fileext = ".docx")
  dir <- tempfile("quipu_qr_test_")
  dir.create(dir)
  on.exit(unlink(c(output, dir), recursive = TRUE, force = TRUE), add = TRUE)

  fill_docx_template(template, list(qr_enlace = "https://example.org/certificate"),
                     output, qr_background = "transparent", qr_border = "match")
  utils::unzip(output, exdir = dir)
  xml <- xml2::read_xml(file.path(dir, "word", "document.xml"))
  ns <- getFromNamespace(".ns_qr", "QuipuDocs")

  drawing <- xml2::xml_find_first(xml,
    "//wps:wsp[wps:spPr/a:blipFill/a:blip]", ns)
  expect_false(inherits(drawing, "xml_missing"))
  expect_length(xml2::xml_find_all(drawing, "wps:txbx//w:t[string-length(normalize-space(.)) > 0]", ns), 0L)
  line <- xml2::xml_find_first(drawing, "wps:spPr/a:ln/a:noFill", ns)
  expect_false(inherits(line, "xml_missing"))

  fallback <- xml2::xml_find_first(xml, "//v:rect[v:imagedata]", ns)
  expect_false(inherits(fallback, "xml_missing"))
  expect_equal(xml2::xml_attr(fallback, "filled"), "f")
  expect_equal(xml2::xml_attr(fallback, "stroked"), "f")
  expect_length(xml2::xml_find_all(fallback, "v:textbox | v:fill", ns), 0L)

  qr_files <- list.files(file.path(dir, "word", "media"),
                         pattern = "^quipu_qr[0-9]+[.]png$", full.names = TRUE)
  expect_length(qr_files, 1L)
  alpha <- magick::image_data(magick::image_read(qr_files), channels = "rgba")[4L, , ]
  expect_true(any(as.integer(alpha) == 0L))
  expect_true(any(as.integer(alpha) == 255L))
})

test_that("template QR border preserves the original shape appearance", {
  template <- test_path("fixtures", "word_qr_shape.docx")
  output <- tempfile(fileext = ".docx")
  dir <- tempfile("quipu_qr_test_")
  dir.create(dir)
  on.exit(unlink(c(output, dir), recursive = TRUE, force = TRUE), add = TRUE)

  fill_docx_template(template, list(qr_enlace = "https://example.org/certificate"),
                     output, qr_background = "transparent", qr_border = "template")
  utils::unzip(output, exdir = dir)
  xml <- xml2::read_xml(file.path(dir, "word", "document.xml"))
  ns <- getFromNamespace(".ns_qr", "QuipuDocs")
  fallback <- xml2::xml_find_first(xml, "//v:rect[v:imagedata]", ns)
  expect_false(inherits(fallback, "xml_missing"))
  expect_true(is.na(xml2::xml_attr(fallback, "filled")))
  expect_true(grepl("4472c4", xml2::xml_attr(fallback, "fillcolor"),
                    ignore.case = TRUE))
})

test_that("transparent QR remains embedded during Word PDF preparation", {
  template <- test_path("fixtures", "word_qr_shape.docx")
  output <- tempfile(fileext = ".docx")
  dir <- tempfile("quipu_qr_pdf_test_")
  dir.create(dir)
  on.exit(unlink(c(output, dir), recursive = TRUE, force = TRUE), add = TRUE)

  fill_docx_template(template, list(qr_enlace = "https://example.org/certificate"),
                     output, qr_background = "transparent", qr_border = "match")
  count <- getFromNamespace(".prepare_docx_pdf_shapes", "QuipuDocs")(output)
  expect_gte(count, 1L)
  utils::unzip(output, exdir = dir)
  xml <- xml2::read_xml(file.path(dir, "word", "document.xml"))
  ns <- getFromNamespace(".ns_qr", "QuipuDocs")
  picture <- xml2::xml_find_first(xml,
    "//a:graphicData/pic:pic/pic:blipFill/a:blip", ns)
  expect_false(inherits(picture, "xml_missing"))
})
