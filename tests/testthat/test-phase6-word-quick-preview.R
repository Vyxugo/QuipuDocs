# Phase 6 UI regression: a Word textbox is not an ordinary paragraph.

.q6_template <- function() testthat::test_path("fixtures", "phase6_word_images.docx")

.q6_dual_template <- function() {
  tmp <- tempfile("quick_fixture_")
  dir.create(tmp)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  zip::unzip(.q6_template(), exdir = tmp)
  fichero <- file.path(tmp, "word", "document.xml")
  xml <- xml2::read_xml(fichero)
  nsw <- .ns_qr[["w"]]
  nsv <- .ns_qr[["v"]]
  nswps <- .ns_qr[["wps"]]
  mc <- "http://schemas.openxmlformats.org/markup-compatibility/2006"
  apertura <- sprintf('<w:p xmlns:w="%s" xmlns:v="%s" xmlns:wps="%s" xmlns:mc="%s">',
                      nsw, nsv, nswps, mc)
  parrafo_texto <- function(campo) paste0(
    '<w:txbxContent><w:p><w:r><w:t>{{', campo,
    '}}</w:t></w:r></w:p></w:txbxContent>')
  moderna <- paste0('<w:drawing><wps:wsp><wps:txbx>',
                    parrafo_texto("duplicado"),
                    '</wps:txbx></wps:wsp></w:drawing>')
  antigua <- function(campo) paste0('<w:pict><v:shape><v:textbox>',
                                   parrafo_texto(campo),
                                   '</v:textbox></v:shape></w:pict>')
  dual <- paste0(apertura,
    '<w:r><w:t>Alternate picture: </w:t></w:r>',
    '<w:r><mc:AlternateContent><mc:Choice Requires="wps">', moderna,
    '</mc:Choice><mc:Fallback>', antigua("duplicado"),
    '</mc:Fallback></mc:AlternateContent></w:r></w:p>')
  legacy <- paste0(apertura,
    '<w:r><w:t>Legacy picture: </w:t></w:r><w:r>',
    antigua("solo_vml"), '</w:r></w:p>')
  seccion <- xml2::xml_find_first(xml, "//w:body/w:sectPr", .ns_qr)
  if (inherits(seccion, "xml_missing")) stop("Missing Word section")
  xml2::xml_add_sibling(seccion, xml2::read_xml(dual), .where = "before")
  xml2::xml_add_sibling(seccion, xml2::read_xml(legacy), .where = "before")
  xml2::write_xml(xml, fichero)
  destino <- tempfile(fileext = ".docx")
  zip::zip(destino, files = list.files(tmp, recursive = TRUE),
           root = tmp, mode = "mirror")
  destino
}

test_that("Quick preview counts each Word shape only once", {
  p <- .parrafos_vista_rapida_word(.q6_template())
  for (campo in c("rect", "oval", "rounded")) {
    expect_equal(sum(grepl(paste0("{{", campo, "}}"), p, fixed = TRUE)), 1L)
    expect_identical(.ubicaciones_campos_word(.q6_template())[[campo]], "shape")
  }
  html <- vista_html_docx(.q6_template(), list(rect = "https://example.org/private.png?token=secret"),
    render_as = c(rect = "image"), image_options = list(rect = list(fit = "fit")))
  expect_equal(lengths(regmatches(html, gregexpr("Shape: Fit", html, fixed = TRUE))), 1L)
  expect_false(grepl("token=secret", html, fixed = TRUE))
  expect_false(grepl("Outside shape", html, fixed = TRUE))
})

test_that("Modern Choice and legacy Fallback never duplicate previews or inline controls", {
  plantilla <- .q6_dual_template()
  posiciones <- .ubicaciones_campos_word(plantilla)
  expect_identical(posiciones$duplicado, "shape")
  expect_identical(posiciones$solo_vml, "shape")
  ps <- .parrafos_vista_rapida_word(plantilla)
  expect_equal(sum(grepl("{{duplicado}}", ps, fixed = TRUE)), 1L)
  expect_equal(sum(grepl("{{solo_vml}}", ps, fixed = TRUE)), 1L)
  html <- vista_html_docx(plantilla,
    list(duplicado = "https://example.org/a.png?secret=1", solo_vml = "x"),
    render_as = c(duplicado = "image", solo_vml = "image"),
    image_options = list(duplicado = list(fit = "fill")))
  expect_equal(lengths(regmatches(html, gregexpr("Shape: Fill", html, fixed = TRUE))), 1L)
  expect_false(grepl("secret=1", html, fixed = TRUE))
})

test_that("A genuine inline field still has its own width", {
  posiciones <- .ubicaciones_campos_word(.q6_template())
  expect_identical(posiciones$foto, "inline")
  expect_identical(posiciones$footer_photo, "inline")
  html <- vista_html_docx(.q6_template(), list(foto = "https://example.org/private?key=private"),
    render_as = c(foto = "image"), image_options = list(foto = list(width_cm = 5)))
  expect_true(grepl("Outside shape: 5 cm", html, fixed = TRUE))
  expect_false(grepl("key=private", html, fixed = TRUE))
})
