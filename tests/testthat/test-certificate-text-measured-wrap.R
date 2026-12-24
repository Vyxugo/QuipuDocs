# Regression: titles from the 10-row fixture must not overflow in Edit or PDF.
# Both representations share .certificate_text_layer().

.test_certificate_long_titles <- c(
  "CONVOCATORIA AL SEMINARIO DE BUENAS PRÁCTICAS EN AGRICULTURA SOSTENIBLE",
  paste("INVITACIÓN AL ENCUENTRO DE INVESTIGACIÓN, EXTENSIÓN AGRARIA",
        "Y TRANSFERENCIA TECNOLÓGICA"),
  paste("INVITACIÓN A MESA DE TRABAJO SOBRE INNOVACIÓN AGRARIA",
        "Y DESARROLLO TERRITORIAL – 2026")
)

test_that("long titles fit inside their boxes with every alignment", {
  layer_for_export <- .quipu_internal(".certificate_text_layer")
  studio_layer <- .quipu_internal(".studio_render_element")
  for (alignment in c("left", "center", "right", "justify")) {
    element <- new_certificate_element("{{asunto}}", x = 50, y = 50,
      size = 28, text_width = 64, alignment = alignment, bold = TRUE)
    for (title in .test_certificate_long_titles) {
      layer <- layer_for_export(element, title, 1000L, 625L)
      dimensions <- magick::image_info(layer)
      expect_equal(dimensions$width[[1L]], 640L)
      expect_gt(dimensions$height[[1L]], as.integer(ceiling(28 * 1.8)))
      rgba <- magick::image_data(layer, channels = "rgba")
      last_column <- dim(rgba)[[2L]]
      # Detect clipped ink at the horizontal boundaries, not just equal PNGs.
      expect_true(all(as.integer(rgba[4L, 1L, ]) == 0L),
        info = paste(alignment, title, "left boundary"))
      expect_true(all(as.integer(rgba[4L, last_column, ]) == 0L),
        info = paste(alignment, title, "right boundary"))
      display <- studio_layer(element, list(asunto = title),
        canvas_width = 1000L, canvas_height = 625L)
      expect_equal(display$text_image_width, dimensions$width[[1L]])
      expect_equal(display$text_image_height, dimensions$height[[1L]])
    }
  }
})

test_that("word wrap measures the actual font rather than character count", {
  measure <- .quipu_internal(".certificate_text_measurer")(
    size = 28, color = "#000000", font = "serif",
    bold = TRUE, italic = FALSE)
  wrap <- .quipu_internal(".certificate_wrap_text_line")
  title <- .test_certificate_long_titles[[3L]]
  limit <- 500
  lines <- wrap(title, limit = limit, measure = measure, gap = 28 * .36)
  expect_gt(length(lines), 1L)
  expect_identical(paste(unlist(strsplit(paste(lines, collapse = " "),
    "[[:space:]]+")), collapse = " "), title)
  for (line in lines) {
    words <- strsplit(line, "[[:space:]]+", perl = TRUE)[[1L]]
    extent <- sum(vapply(words, measure, numeric(1))) +
      max(0, length(words) - 1L) * 28 * .36
    expect_true(extent <= limit + 1,
      info = sprintf("Line exceeds width (%.2f > %.2f): %s",
        extent, limit + 1, line))
  }
})

test_that("overlong single words are broken without spilling outside", {
  layer_for_export <- .quipu_internal(".certificate_text_layer")
  word <- "EXTRAORDINARIAMENTEEXTENDIDASINSEPARACIONES"
  for (alignment in c("left", "justify")) {
    element <- new_certificate_element(word, x = 50, y = 50,
      size = 26, text_width = 24, alignment = alignment, bold = TRUE)
    layer <- layer_for_export(element, word, 1000L, 625L)
    expect_equal(magick::image_info(layer)$width[[1L]], 240L)
    expect_gt(magick::image_info(layer)$height[[1L]],
      as.integer(ceiling(26 * 1.8)))
    rgba <- magick::image_data(layer, channels = "rgba")
    expect_true(all(as.integer(rgba[4L, 1L, ]) == 0L))
    expect_true(all(as.integer(rgba[4L, dim(rgba)[[2L]], ]) == 0L))
  }
})

test_that("Automatic boxes keep short text on one line at any size", {
  for (width in c(1000, 3508)) for (size in c(12, 56)) {
    element <- new_certificate_element(text = "CERTIFICADO DE PRUEBA", size = size,
                                     bold = TRUE)
    layer <- .quipu_internal(".certificate_text_layer")(
      element, "CERTIFICADO DE PRUEBA", width, round(width * .7))
    pixels <- size * width / 1000
    height <- magick::image_info(layer)$height
    expect_lte(height, max(.quipu_internal(".certificate_text_line_height")(pixels),
                           ceiling(pixels * 1.8)))
  }
})
