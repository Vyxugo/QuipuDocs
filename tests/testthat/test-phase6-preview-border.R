# Phase 6 regression additions for dynamic shape borders and unassigned fields.
# Intentionally network-free; rendering quality also needs a manual Word check.

.p6_template <- function() testthat::test_path("fixtures", "phase6_word_images.docx")
.p6_photo <- function() {
  f <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(120, 60, color = "#1188AA"), f)
  f
}
.p6_xml <- function(file) {
  d <- tempfile("p6_xml_")
  dir.create(d)
  on.exit(unlink(d, recursive = TRUE), add = TRUE)
  zip::unzip(file, exdir = d)
  xml2::read_xml(file.path(d, "word", "document.xml"))
}

# This fixture has three modern DrawingML shapes with an original a:ln.
test_that("Dynamic Image shapes have no border by default, except when preserved", {
  img <- .p6_photo()
  out <- tempfile(fileext = ".docx")
  rellenar_docx(.p6_template(),
    list(rect = img, oval = img, rounded = img), out,
    render_as = c(rect = "image", oval = "image", rounded = "image"),
    image_options = list(oval = list(fit = "fill", preserve_shape_border = TRUE)))
  xml <- .p6_xml(out)
  ns <- c(wps = "http://schemas.microsoft.com/office/word/2010/wordprocessingShape",
          a = "http://schemas.openxmlformats.org/drawingml/2006/main")
  shapes <- xml2::xml_find_all(xml, "//wps:wsp", ns)
  expect_equal(length(shapes), 3L)
  borders <- lapply(shapes, function(s) xml2::xml_find_first(s, "wps:spPr/a:ln", ns))
  expect_true(all(!vapply(borders, inherits, logical(1), "xml_missing")))
  expect_equal(length(xml2::xml_find_all(borders[[1L]], "a:noFill", ns)), 1L)
  expect_equal(length(xml2::xml_find_all(borders[[2L]], "a:noFill", ns)), 0L)
  expect_equal(length(xml2::xml_find_all(borders[[3L]], "a:noFill", ns)), 1L)
  # No geometries and physical dimensions were changed by the border option.
  original <- .p6_xml(.p6_template())
  geom <- function(x) xml2::xml_attr(xml2::xml_find_all(x, "//wps:spPr/a:prstGeom", ns), "prst")
  expect_identical(geom(xml), geom(original))
})

test_that("Invalid border value is rejected and does not generate a file", {
  img <- .p6_photo()
  out <- tempfile(fileext = ".docx")
  expect_error(rellenar_docx(.p6_template(), list(rect = img), out,
    render_as = c(rect = "image"),
    image_options = list(rect = list(preserve_shape_border = "yes"))),
    "Invalid Preserve shape border")
  expect_false(file.exists(out))
})

test_that("Preview keeps unassigned placeholders without changing normal exports", {
  template <- .p6_template()
  original <- list(nombre = "Ana", rect = "", oval = "")
  preview <- tempfile(fileext = ".docx")
  rellenar_docx(template, original, preview,
    render_as = c(rect = "text", oval = "text"),
    preserve_unassigned = c("rect", "oval"))
  xml <- as.character(.p6_xml(preview))
  expect_true(grepl("{{rect}}", xml, fixed = TRUE))
  expect_true(grepl("{{oval}}", xml, fixed = TRUE))
  expect_true(grepl("Ana", xml, fixed = TRUE))
  normal <- tempfile(fileext = ".docx")
  rellenar_docx(template, original, normal,
    render_as = c(rect = "text", oval = "text"))
  expect_false(grepl("{{rect}}", as.character(.p6_xml(normal)), fixed = TRUE))
  quick <- vista_html_docx(template, original, preserve_unassigned = "rect")
  expect_true(grepl("{{rect}}", quick, fixed = TRUE))
})

test_that("Static Word media remains byte-identical after preview generation", {
  template <- system.file("plantillas", "oficio_invitacion.docx", package = "chasqui")
  expect_true(nzchar(template))
  out <- tempfile(fileext = ".docx")
  rellenar_docx(template, list(nombre = "Ana"), out,
    preserve_unassigned = "cargo")
  before <- tempfile("original_media_")
  after <- tempfile("rendered_media_")
  dir.create(before)
  dir.create(after)
  on.exit(unlink(c(before, after), recursive = TRUE), add = TRUE)
  zip::unzip(template, exdir = before)
  zip::unzip(out, exdir = after)
  original_media <- list.files(file.path(before, "word", "media"),
                               full.names = FALSE)
  expect_gt(length(original_media), 0L)
  for (name in original_media) {
    src <- file.path(before, "word", "media", name)
    dst <- file.path(after, "word", "media", name)
    expect_true(file.exists(dst))
    expect_identical(unname(tools::md5sum(src)), unname(tools::md5sum(dst)))
  }
})
