# Quipu regression tests use the definitive API and contracts.

test_that("Certificate elements round-trip under schema version three", {
  item <- .quipu_element("{{name}}", x = 22.5, y = 31.25)
  file <- tempfile(fileext = ".json")
  QuipuDocs::save_design(list(item), file)
  restored <- QuipuDocs::read_design(file)
  expect_identical(restored[[1L]]$id, item$id)
  expect_equal(restored[[1L]]$x, 22.5)
})

test_that("Certificate design explicitly rejects duplicate object identities", {
  item <- .quipu_element("Hello")
  file <- tempfile(fileext = ".json")
  expect_error(QuipuDocs::save_design(list(item, item), file))
})

test_that("Certificate design allows text alignments without changing coordinates", {
  for (align in c("left", "center", "right", "justify")) {
    item <- .quipu_element("Example", alignment = align, x = 17.5)
    expect_identical(item$alignment, align)
    expect_equal(item$x, 17.5)
  }
})

test_that("Certificate text layers remain visible in raster previews", {
  background <- magick::image_blank(600, 400, color = "white")
  file <- tempfile(fileext = ".png")
  magick::image_write(background, file)

  for (alignment in c("left", "center", "right", "justify")) {
    element <- .quipu_element("Visible certificate text", x = 50, y = 50,
      size = 50, alignment = alignment)
    layer <- .quipu_internal(".certificate_text_layer")(
      element, element$text, 600, 400)
    alpha <- magick::image_data(layer, channels = "rgba")[4L, , ]
    expect_true(any(as.integer(alpha) > 0L))

    rendered <- QuipuDocs::render_certificate(file, list(element))
    expect_false(identical(magick::image_data(rendered, channels = "rgb"),
      magick::image_data(background, channels = "rgb")))
  }
})

test_that("Automatic text width matches the rendered glyph bounds", {
  caption <- "Chachapoyas, October 13, 2026"
  render_layer <- .quipu_internal(".certificate_text_layer")
  for (alignment in c("left", "center", "right")) {
    element <- .quipu_element(caption, alignment = alignment, size = 17)
    layer <- render_layer(element, caption, 1000, 625)
    box_width <- magick::image_info(layer)$width[[1L]]
    ink_width <- magick::image_info(magick::image_trim(layer))$width[[1L]]
    expect_lte(box_width - ink_width, 16)
  }
})
