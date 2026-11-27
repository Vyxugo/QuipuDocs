test_that("Certificate QR cache reuses only identical QR images", {
  qr_image <- .quipu_internal(".certificate_qr_image")
  cache <- new.env(parent = emptyenv())
  first <- qr_image("https://example.org/one", 160L, "#000000", "#FFFFFF", cache)
  reused <- qr_image("https://example.org/one", 160L, "#000000", "#FFFFFF", cache)
  expect_identical(first, reused)
  expect_equal(get(".qr_cached_pixels", cache), 160^2)

  variants <- list(
    list("https://example.org/two", 160L, "#000000", "#FFFFFF"),
    list("https://example.org/one", 200L, "#000000", "#FFFFFF"),
    list("https://example.org/one", 160L, "#333333", "#FFFFFF"),
    list("https://example.org/one", 160L, "#000000", "#FFFFFF00")
  )
  for (variant in variants) {
    do.call(qr_image, c(variant, list(cache = cache)))
  }
  expect_equal(length(ls(cache, all.names = TRUE)), 6L)
})

test_that("Certificate QR caching preserves rendered pixels", {
  background <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(640, 420, "white"), background)
  element <- QuipuDocs::new_certificate_element(
    "{{enlace}}", type = "qr", size = 64, x = 50, y = 50,
    qr_background = "transparent")
  values <- list(enlace = "https://example.org/one")
  uncached <- QuipuDocs::render_certificate(background, list(element), values)
  cache <- new.env(parent = emptyenv())
  first <- QuipuDocs::render_certificate(background, list(element), values,
    qr_cache = cache)
  second <- QuipuDocs::render_certificate(background, list(element), values,
    qr_cache = cache)
  expect_identical(magick::image_data(uncached, channels = "rgba"),
    magick::image_data(first, channels = "rgba"))
  expect_identical(magick::image_data(first, channels = "rgba"),
    magick::image_data(second, channels = "rgba"))
})

test_that("Batch certificate QR cache leaves document outputs unchanged", {
  background <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(400, 250, "white"), background)
  element <- QuipuDocs::new_certificate_element(
    "{{enlace}}", type = "qr", size = 60, x = 50, y = 50)
  data <- data.frame(
    nombre = c("A", "B", "C"),
    enlace = c("https://example.org/a", "https://example.org/a",
      "https://example.org/b"), stringsAsFactors = FALSE)
  output_dir <- tempfile("quipu_qr_cache_")
  batch <- QuipuDocs::generate_batch(data, background, output_dir = output_dir,
    formats = "png", elements = list(element), dpi = 72L,
    filename_pattern = "{{nombre}}")
  expect_equal(length(batch$files), 3L)
  expect_equal(nrow(batch$errors), 0L)
  for (row in seq_len(nrow(data))) {
    manual <- QuipuDocs::render_certificate(background, list(element),
      values = list(enlace = data$enlace[[row]]),
      output_width = .quipu_internal(".certificate_pixel_dimensions")(
        background, 72L)[["width"]])
    exported <- magick::image_read(batch$files[[row]])
    expect_identical(magick::image_data(exported, channels = "rgb"),
      magick::image_data(manual, channels = "rgb"))
  }
})
