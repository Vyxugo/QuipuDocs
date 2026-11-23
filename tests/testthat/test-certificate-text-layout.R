test_that("Text line spacing scales with the font size", {
  spacing <- .quipu_internal(".certificate_text_line_height")
  for (size in c(6, 17, 24, 42, 80)) {
    expect_equal(spacing(size), as.integer(ceiling(size * 1.15)))
  }
})

test_that("Text line spacing matches the studio without clipping glyphs", {
  draw <- .quipu_internal(".certificate_text_layer")
  content <- "Águila, Ñandú gy j\nSegunda línea"
  for (alignment in c("left", "center", "right", "justify")) {
    for (bold in c(FALSE, TRUE)) {
      element <- .quipu_element(content, size = 24, alignment = alignment,
        bold = bold, text_width = 60)
      layer <- draw(element, content, 1000, 625)
      dimensions <- magick::image_info(layer)
      expect_equal(dimensions$width[[1L]], 600L)
      expect_equal(dimensions$height[[1L]],
        as.integer(ceiling(24 * 1.8) + ceiling(24 * 1.15)))
      alpha <- magick::image_data(layer, channels = "rgba")[4L, , ]
      expect_true(any(as.integer(alpha) > 0L))
    }
  }
})

test_that("A fixed text box retains its dimensions and center", {
  draw <- .quipu_internal(".certificate_text_layer")
  element <- .quipu_element("Chachapoyas, {{fecha}}", size = 17,
    alignment = "right", text_width = 28, text_height = 10,
    x = 80, y = 75)
  layer <- draw(element, "Chachapoyas, October 13, 2026", 1000, 625)
  dimensions <- magick::image_info(layer)
  expect_equal(dimensions$width[[1L]], 280L)
  expect_equal(dimensions$height[[1L]], 63L)
  expect_equal(element$x, 80)
  expect_equal(element$y, 75)
})

test_that("Fixed text box height rounds fractional pixels consistently", {
  draw <- .quipu_internal(".certificate_text_layer")
  element <- .quipu_element("A", size = 6, text_width = 28,
    text_height = 10)
  heights <- c(605L, 615L, 624L, 625L, 626L)
  expected <- c(61L, 62L, 62L, 63L, 63L)
  for (index in seq_along(heights)) {
    layer <- draw(element, "A", 1000, heights[[index]])
    expect_equal(magick::image_info(layer)$height[[1L]], expected[[index]],
      info = paste("canvas height:", heights[[index]]))
  }
})
