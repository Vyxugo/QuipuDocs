test_that("Certificate graphics cache preserves pixels across different rows", {
  background <- tempfile(fileext = ".png")
  logo <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(640, 400, color = "#F9E8CF"),
    background)
  magick::image_write(magick::image_blank(140, 90, color = "#2480A3"), logo)
  elements <- list(
    QuipuDocs::new_certificate_element("{{nombre}}", x = 50, y = 20,
      size = 24, text_width = 60),
    QuipuDocs::new_certificate_element("{{logo}}", type = "image", x = 50,
      y = 50, image_width = 20, image_height = 25, image_fit = "fit"),
    QuipuDocs::new_certificate_element("{{enlace}}", type = "qr", x = 82,
      y = 78, size = 52)
  )
  cache <- new.env(hash = TRUE, parent = emptyenv())
  rows <- list(
    list(nombre = "Ana", logo = logo, enlace = "https://example.org/a"),
    list(nombre = "Luis", logo = logo, enlace = "https://example.org/b"),
    list(nombre = "Ana", logo = logo, enlace = "https://example.org/a")
  )
  for (values in rows) {
    reference <- QuipuDocs::render_certificate(background, elements, values,
      output_width = 900L)
    cached <- QuipuDocs::render_certificate(background, elements, values,
      output_width = 900L, render_cache = cache)
    expect_identical(magick::image_data(cached, channels = "rgba"),
      magick::image_data(reference, channels = "rgba"))
  }
  expect_true(get(".render_cached_pixels", envir = cache) > 0)
  expect_true(length(ls(cache, all.names = TRUE)) >= 3L)
})

test_that("Graphics cache separates dimensions, fit modes and file versions", {
  logo <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(100, 60, color = "#AABBCC"), logo)
  asset_key <- .quipu_internal(".certificate_render_asset_key")
  asset_image <- .quipu_internal(".certificate_cached_image_layer")
  cache <- new.env(hash = TRUE, parent = emptyenv())
  fit <- asset_image(logo, 100L, 80L, "fit", cache)
  expect_identical(fit, asset_image(logo, 100L, 80L, "fit", cache))
  expect_false(identical(
    magick::image_data(fit, channels = "rgba"),
    magick::image_data(asset_image(logo, 100L, 80L, "fill", cache),
                       channels = "rgba")))
  expect_equal(magick::image_info(asset_image(logo, 120L, 80L, "fit", cache))$width,
    120L)
  before <- asset_key("image", logo, 100L, 80L, "fit")
  Sys.setFileTime(logo, Sys.time() + 10)
  after <- asset_key("image", logo, 100L, 80L, "fit")
  expect_false(identical(before, after))
})

test_that("Graphics cache respects its pixel budget", {
  store <- .quipu_internal(".certificate_store_render_asset")
  cache <- new.env(hash = TRUE, parent = emptyenv())
  assign(".render_cached_pixels", 12e6, envir = cache)
  store(cache, "not_stored", magick::image_blank(20, 20, "white"))
  expect_false(exists("not_stored", envir = cache, inherits = FALSE))
  expect_equal(get(".render_cached_pixels", envir = cache), 12e6)
})

test_that("Batch certificate images match uncached rendering", {
  background <- tempfile(fileext = ".png")
  logo <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(400, 250, "#EEEEDD"), background)
  magick::image_write(magick::image_blank(50, 50, "#2266CC"), logo)
  elements <- list(
    QuipuDocs::new_certificate_element("{{nombre}}", x = 50, y = 25),
    QuipuDocs::new_certificate_element("{{logo}}", type = "image",
      x = 50, y = 55, image_width = 20, image_height = 20)
  )
  data <- data.frame(nombre = c("Ana", "Luis"), logo = c(logo, logo),
    stringsAsFactors = FALSE)
  batch <- QuipuDocs::generate_batch(data, background,
    output_dir = tempfile("quipu_render_cache_"), formats = "png",
    elements = elements, dpi = 72L, filename_pattern = "{{nombre}}")
  expect_equal(nrow(batch$errors), 0L)
  expect_length(batch$files, 2L)
  width <- .quipu_internal(".certificate_pixel_dimensions")(
    background, 72L)[["width"]]
  for (row in seq_len(nrow(data))) {
    reference <- QuipuDocs::render_certificate(background, elements,
      values = as.list(data[row, , drop = FALSE]), output_width = width)
    # Compare the same PNG round trip; file encoding can change
    # channel values by one level relative to the in-memory image.
    reference_png <- tempfile(fileext = ".png")
    magick::image_write(reference, reference_png, format = "png",
      density = "72x72")
    exported <- magick::image_read(batch$files[[row]])
    expected <- magick::image_read(reference_png)
    unlink(reference_png)
    expect_identical(magick::image_data(exported, channels = "rgb"),
      magick::image_data(expected, channels = "rgb"))
  }
})
