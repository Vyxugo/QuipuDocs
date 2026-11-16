# Regresión: imágenes dinámicas dentro de figuras Word en el visor PDF

test_that("la conversión previa no toca el DOCX si no hay imágenes dinámicas", {
  plantilla <- testthat::test_path("fixtures", "oficio_qr_forma_word.docx")
  salida <- tempfile(fileext = ".docx")
  file.copy(plantilla, salida)
  antes <- unname(tools::md5sum(salida))
  expect_identical(.preparar_docx_pdf_figuras(salida), 0L)
  expect_identical(unname(tools::md5sum(salida)), antes)
})

test_that("el QR en un rectángulo se convierte en imagen PDF estándar", {
  skip_if_not_installed("qrcode")
  plantilla <- testthat::test_path("fixtures", "oficio_qr_forma_word.docx")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(plantilla, list(qr_enlace = "https://example.org/qr-forma"),
                salida, render_as = c(qr_enlace = "qr"))
  directorio <- tempfile("quipu_qa_")
  dir.create(directorio)
  on.exit(unlink(directorio, recursive = TRUE), add = TRUE)
  zip::unzip(salida, exdir = directorio)
  original <- xml2::read_xml(file.path(directorio, "word", "document.xml"))
  expect_length(xml2::xml_find_all(original,
    "//wps:wsp/wps:spPr/a:blipFill/a:blip", .ns_qr), 1L)
  expect_identical(.preparar_docx_pdf_figuras(salida), 1L)
  unlink(directorio, recursive = TRUE)
  dir.create(directorio)
  zip::unzip(salida, exdir = directorio)
  nuevo <- xml2::read_xml(file.path(directorio, "word", "document.xml"))
  expect_length(xml2::xml_find_all(nuevo,
    "//a:graphicData[@uri='http://schemas.openxmlformats.org/drawingml/2006/picture']/pic:pic/pic:blipFill/a:blip",
    .ns_qr), 1L)
  expect_length(xml2::xml_find_all(nuevo,
    "//a:graphicData/pic:pic/pic:spPr/a:xfrm/a:ext[@cx='1800000'][@cy='1800000']",
    .ns_qr), 1L)
  expect_length(xml2::xml_find_all(nuevo, "//v:rect/v:imagedata", .ns_qr), 1L)
  expect_identical(.preparar_docx_pdf_figuras(salida), 0L)
})

test_that("la imagen en rectángulo conserva su posición y relación", {
  skip_if_not_installed("magick")
  foto <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(40, 30, "blue"), foto,
                      format = "png")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(testthat::test_path("fixtures", "phase6_word_images.docx"),
    list(rect = foto), salida, render_as = c(rect = "image"))
  expect_identical(.preparar_docx_pdf_figuras(salida), 1L)
  d <- tempfile("quipu_qa_")
  dir.create(d)
  on.exit(unlink(d, recursive = TRUE), add = TRUE)
  zip::unzip(salida, exdir = d)
  xml <- xml2::read_xml(file.path(d, "word", "document.xml"))
  expect_length(xml2::xml_find_all(xml,
    "//a:graphicData/pic:pic/pic:blipFill/a:blip", .ns_qr), 1L)
  expect_length(xml2::xml_find_all(xml,
    "//wps:wsp[wps:spPr/a:prstGeom[@prst='ellipse']]", .ns_qr), 1L)
})

test_that("la vista PDF usa el ajuste solo después de rellenar DOCX", {
  archivo <- system.file("app", "modulos", "servidor",
    "previsualizacion_pdf.R", package = "quipu", mustWork = TRUE)
  texto <- paste(readLines(archivo, warn = FALSE), collapse = "\n")
  pos <- regexpr("rellenar_docx(", texto, fixed = TRUE)[[1L]]
  ajuste <- regexpr(".preparar_docx_pdf_figuras(candidate)", texto,
                    fixed = TRUE)[[1L]]
  conversion <- regexpr("docx_a_pdf(candidate", texto, fixed = TRUE)[[1L]]
  expect_true(pos > 0 && ajuste > pos && conversion > ajuste)
})
