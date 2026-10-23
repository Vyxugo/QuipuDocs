# Phase 6 final: proportional inline images, safe page bounds, and fixed media.

.s6_docx <- function() testthat::test_path("fixtures", "phase6_word_images.docx")
.s6_png <- function(width = 400L, height = 200L) {
  f <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(width, height, color = "#31774F"),
                      path = f, format = "png")
  f
}
.s6_extent <- function(docx, part = "document.xml") {
  d <- tempfile("s6_xml_")
  dir.create(d)
  on.exit(unlink(d, recursive = TRUE), add = TRUE)
  zip::unzip(docx, exdir = d)
  xml <- xml2::read_xml(file.path(d, "word", part))
  nodos <- xml2::xml_find_all(xml,
    "//wp:inline[wp:docPr[@name='Chasqui image']]/wp:extent", .ns_qr)
  lapply(nodos, function(x) c(width = as.numeric(xml2::xml_attr(x, "cx")),
                              height = as.numeric(xml2::xml_attr(x, "cy"))))
}

test_that("Word marker contexts distinguish shapes, inline and footer", {
  x <- .ubicaciones_campos_word(.s6_docx())
  expect_true("inline" %in% x$foto)
  expect_true("inline" %in% x$footer_photo)
  expect_true("shape" %in% x$rect)
  expect_true("shape" %in% x$oval)
  expect_true("shape" %in% x$rounded)
  expect_false("inline" %in% x$rect)
})

test_that("Outside Word shapes width is per field and height is proportional", {
  skip_if_not_installed("magick")
  foto <- .s6_png()
  destino <- tempfile(fileext = ".docx")
  rellenar_docx(.s6_docx(),
    list(foto = foto, footer_photo = foto), destino,
    render_as = c(foto = "image", footer_photo = "image"),
    image_options = list(foto = list(width_cm = 5, fit = "fill"),
                         footer_photo = list(width_cm = 3)))
  body <- .s6_extent(destino)
  foot <- .s6_extent(destino, "footer1.xml")
  expect_length(body, 1L)
  expect_length(foot, 1L)
  expect_equal(body[[1L]][["width"]] / 360000, 5, tolerance = 1e-4)
  expect_equal(body[[1L]][["height"]] / 360000, 2.5, tolerance = 1e-4)
  expect_equal(foot[[1L]][["width"]] / 360000, 3, tolerance = 1e-4)
  expect_equal(foot[[1L]][["height"]] / 360000, 1.5, tolerance = 1e-4)
})

test_that("Overwide and portrait images fit the Word page without distortion", {
  skip_if_not_installed("magick")
  foto <- .s6_png(200L, 500L)
  destino <- tempfile(fileext = ".docx")
  rellenar_docx(.s6_docx(), list(foto = foto), destino,
    render_as = c(foto = "image"),
    image_options = list(foto = list(width_cm = 40)))
  d <- tempfile("s6_page_"); dir.create(d)
  on.exit(unlink(d, recursive = TRUE), add = TRUE)
  zip::unzip(.s6_docx(), exdir = d)
  limite <- .limites_pagina_word(d)
  body <- .s6_extent(destino)
  expect_length(body, 1L)
  ancho <- body[[1L]][["width"]] / 360000
  alto <- body[[1L]][["height"]] / 360000
  expect_lte(ancho, limite$width + 1e-3)
  expect_lte(alto, limite$height + 1e-3)
  expect_equal(alto / ancho, 2.5, tolerance = 1e-4)
})

test_that("Fixed template images remain byte-for-byte intact", {
  skip_if_not_installed("magick")
  plantilla <- tempfile(fileext = ".docx")
  fuente <- tempfile("s6_template_")
  dir.create(fuente)
  on.exit(unlink(fuente, recursive = TRUE), add = TRUE)
  zip::unzip(.s6_docx(), exdir = fuente)
  media <- file.path(fuente, "word", "media")
  dir.create(media, recursive = TRUE, showWarnings = FALSE)
  logo <- file.path(media, "original_logo.png")
  file.copy(.s6_png(120L, 60L), logo)
  archivo_rel <- file.path(fuente, "word", "_rels", "document.xml.rels")
  rel <- xml2::read_xml(archivo_rel)
  xml2::xml_add_child(rel, xml2::read_xml(paste0(
    '<Relationship xmlns="http://schemas.openxmlformats.org/package/2006/relationships" ',
    'Id="rIdStaticPic" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" ',
    'Target="media/original_logo.png"/>')))
  xml2::write_xml(rel, archivo_rel)
  archivo_doc <- file.path(fuente, "word", "document.xml")
  xml <- xml2::read_xml(archivo_doc)
  parrafo <- xml2::xml_find_first(xml, "//w:body/w:p[1]", .ns_qr)
  xml2::xml_add_child(parrafo, xml2::read_xml(
    .xml_run_image("rIdStaticPic", 1080000, 540000, 16000L)))
  xml2::write_xml(xml, archivo_doc)
  ct <- file.path(fuente, "[Content_Types].xml")
  tipos <- xml2::read_xml(ct)
  png <- xml2::xml_find_all(tipos, "//*[local-name()='Default' and @Extension='png']")
  if (!length(png)) {
    xml2::xml_add_child(tipos, xml2::read_xml(
      '<Default xmlns="http://schemas.openxmlformats.org/package/2006/content-types" Extension="png" ContentType="image/png"/>'))
    xml2::write_xml(tipos, ct)
  }
  zip::zip(plantilla, files = list.files(fuente, recursive = TRUE),
           root = fuente, mode = "mirror")
  salida <- tempfile(fileext = ".docx")
  foto <- .s6_png()
  rellenar_docx(plantilla, list(foto = foto, rect = foto), salida,
    render_as = c(foto = "image", rect = "image"))
  resultado <- tempfile("s6_done_"); dir.create(resultado)
  on.exit(unlink(resultado, recursive = TRUE), add = TRUE)
  zip::unzip(salida, exdir = resultado)
  guardado <- file.path(resultado, "word", "media", "original_logo.png")
  expect_true(file.exists(guardado))
  expect_identical(unname(tools::md5sum(logo)), unname(tools::md5sum(guardado)))
  rel_sal <- xml2::read_xml(file.path(resultado, "word", "_rels", "document.xml.rels"))
  expect_length(xml2::xml_find_all(rel_sal,
    "//*[local-name()='Relationship' and @Id='rIdStaticPic' and @Target='media/original_logo.png']"), 1L)
  doc_sal <- xml2::read_xml(file.path(resultado, "word", "document.xml"))
  expect_length(xml2::xml_find_all(doc_sal,
    "//*[local-name()='blip' and @*[local-name()='embed']='rIdStaticPic']"), 1L)
})
