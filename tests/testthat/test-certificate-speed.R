.speed_text <- function(...) new_certificate_element(
  "Certificado de prueba para una persona", 50, 40, 40, id = "text", ...)

test_that("Text sizes are measured without drawing and match the layer", {
  for (alignment in c("center", "justify")) for (box in c(0, 25)) {
    element <- .speed_text(alignment = alignment, text_width = box,
                           text_height = if (box) 5 else 0)
    size <- .certificate_text_layer(element, element$text, 900, 600, size_only = TRUE)
    info <- magick::image_info(.certificate_text_layer(element, element$text, 900, 600))
    expect_equal(unname(size), c(info$width, info$height))
  }
})

test_that("Cached text layers keep the same pixels", {
  cache <- new.env(parent = emptyenv())
  element <- .speed_text()
  pixels <- function(image) magick::image_data(image, "rgba")
  plain <- pixels(.certificate_text_layer(element, element$text, 900, 600))
  expect_identical(pixels(.certificate_cached_text_layer(
    element, element$text, 900, 600, cache)), plain)
  expect_identical(pixels(.certificate_cached_text_layer(
    element, element$text, 900, 600, cache)), plain)
  other <- .speed_text(color = "#FF0000")
  expect_false(identical(pixels(.certificate_cached_text_layer(
    other, other$text, 900, 600, cache)), plain))
})

test_that("A QR without data is previewed as a square of its real size", {
  background <- tempfile(fileext = ".png")
  on.exit(unlink(background))
  magick::image_write(magick::image_blank(1000, 600, "white"), background)
  qr <- new_certificate_element("{{link}}", 50, 50, 200, type = "qr")
  image <- render_certificate(background, list(qr), preview = TRUE)
  box <- magick::image_info(magick::image_trim(image))
  expect_lte(abs(box$width - 200), 3)
  expect_equal(box$width, box$height)
})

test_that("Word archives that expand without limit are rejected", {
  archive <- function(size, files = 1L)
    data.frame(Name = rep("word/document.xml", files), Length = size)
  expect_true(.is_reasonable_archive(archive(5e6)))
  expect_false(.is_reasonable_archive(archive(5e9)))
  expect_false(.is_reasonable_archive(archive(1, 30000L)))
})
