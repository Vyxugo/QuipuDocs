# The editor must display the precise ImageMagick layer used in PDF export.
# These fixtures are deliberately synthetic, avoiding production recipient data.

test_that("Edit text raster equals the actual export text layer", {
  image_data <- .quipu_internal(".studio_render_element")
  layer_for_export <- .quipu_internal(".certificate_text_layer")
  cases <- list(
    list(alignment = "left", bold = FALSE, italic = FALSE, text_width = 42),
    list(alignment = "center", bold = TRUE, italic = FALSE, text_width = 65),
    list(alignment = "right", bold = FALSE, italic = TRUE, text_width = 54),
    list(alignment = "justify", bold = TRUE, italic = FALSE, text_width = 65),
    list(alignment = "center", bold = TRUE, italic = FALSE, text_width = 0)
  )
  text <- paste("INVITACIÓN A UN ENCUENTRO DE INVESTIGACIÓN, EXTENSIÓN",
    "Y TRANSFERENCIA TECNOLÓGICA")
  for (case in cases) {
    element <- do.call(new_certificate_element,
      c(list(text = "{{asunto}}", x = 50, y = 42, size = 28,
        text_height = 0), case))
    values <- list(asunto = text)
    display <- image_data(element, values,
      canvas_width = 1000L, canvas_height = 625L)
    expect_true(startsWith(display$text_image, "data:image/png;base64,"))
    expect_identical(display$text, text)
    expect_identical(display$text_image_state$alignment, case$alignment)
    expect_equal(display$text_image_canvas_width, 1000L)
    expect_equal(display$text_image_canvas_height, 625L)
    actual_image <- magick::image_read(jsonlite::base64_dec(sub(
      "^data:image/png;base64,", "", display$text_image)))
    export_layer <- layer_for_export(element, text, 1000L, 625L)
    # Edit transports its layer through a PNG. Comparing it directly
    # with the in-memory ImageMagick layer can differ by one channel level
    # due to PNG quantization. Normalize BOTH sides through the same PNG
    # round-trip, then require pixel-for-pixel identity (all four channels).
    export_png <- magick::image_read(magick::image_write(
      export_layer, format = "png"))
    expect_identical(magick::image_data(actual_image, channels = "rgba"),
      magick::image_data(export_png, channels = "rgba"),
      info = paste("alignment", case$alignment))
    expect_equal(display$text_image_width,
      magick::image_info(export_layer)$width[[1L]])
    expect_equal(display$text_image_height,
      magick::image_info(export_layer)$height[[1L]])
  }
})

test_that("The editor layer composes at the PDF export anchor", {
  dims <- c(width = 1000L, height = 625L)
  bg_path <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(dims[["width"]], dims[["height"]],
    color = "white"), bg_path)
  element <- new_certificate_element("{{asunto}}", x = 48, y = 52,
    size = 24, text_width = 55, alignment = "center", bold = TRUE)
  values <- list(asunto = paste("CONVOCATORIA AL SEMINARIO DE BUENAS",
    "PRÁCTICAS EN AGRICULTURA SOSTENIBLE"))
  display <- .quipu_internal(".studio_render_element")(
    element, values, dims[["width"]], dims[["height"]])
  # The exporter composites the original in-memory layer, not the PNG
  # round-tripped copy displayed by the browser. Test its exact placement
  # using the original layer, while the preceding test verifies the PNG.
  layer <- .quipu_internal(".certificate_text_layer")(
    element, values[["asunto"]], dims[["width"]], dims[["height"]])
  expect_equal(display$text_image_width,
    magick::image_info(layer)$width[[1L]])
  expect_equal(display$text_image_height,
    magick::image_info(layer)$height[[1L]])
  offset <- .quipu_internal(".format_image_offset")(
    element$x / 100 * dims[["width"]] - display$text_image_width / 2,
    element$y / 100 * dims[["height"]] - display$text_image_height / 2)
  expected <- magick::image_composite(
    magick::image_read(bg_path), layer, offset = offset)
  pdf_image <- render_certificate(bg_path, list(element), values,
    output_width = dims[["width"]])
  expect_identical(magick::image_data(expected, channels = "rgba"),
    magick::image_data(pdf_image, channels = "rgba"))
})

test_that("Long auto-width titles wrap inside the certificate area", {
  element <- new_certificate_element("{{asunto}}", x = 50, y = 50,
    size = 30, bold = TRUE, alignment = "center")
  text <- paste("INVITACIÓN A MESA DE TRABAJO SOBRE INNOVACIÓN AGRARIA",
    "Y DESARROLLO TERRITORIAL – 2026")
  layer <- .quipu_internal(".certificate_text_layer")(
    element, text, width = 1000L, height = 625L)
  info <- magick::image_info(layer)
  expect_lte(info$width[[1L]], 980L)
  expect_gt(info$height[[1L]], as.integer(ceiling(30 * 1.8)))
})

test_that("Client text preview keeps editing and dirty-state fallback", {
  js <- paste(readLines(system.file("app", "www", "quipu-studio.js",
    package = "QuipuDocs"), warn = FALSE), collapse = "\n")
  css <- paste(readLines(system.file("app", "www", "quipu.css",
    package = "QuipuDocs"), warn = FALSE), collapse = "\n")
  server <- paste(readLines(system.file("app", "modules", "server",
    "certificate_preview.R", package = "QuipuDocs"), warn = FALSE),
    collapse = "\n")
  expect_match(js, "hasCurrentTextImage", fixed = TRUE)
  expect_match(js, "has-text-raster", fixed = TRUE)
  expect_match(js, "beginInlineTextEdit", fixed = TRUE)
  expect_match(js, "studioSync.enqueue", fixed = TRUE)
  expect_match(css, ".qp-studio-object.is-editing .qp-studio-text-raster",
    fixed = TRUE)
  expect_match(server, "studio_export_dimensions", fixed = TRUE)
  expect_match(server, "input$certificado_dpi", fixed = TRUE)
  expect_match(server, "el$text_width, el$text_height", fixed = TRUE)
  expect_match(server, "if (el$text_width <= 0) el$x", fixed = TRUE)
})
