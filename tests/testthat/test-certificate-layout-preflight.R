# Layout warnings must not change the design, data or exported files.
test_that("fixed-height text that expands is reported per source row", {
  background <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(1000, 625, "white"), background)
  element <- new_certificate_element("{{asunto}}", x = 50, y = 50,
    size = 28, text_width = 30, text_height = 9,
    alignment = "center", bold = TRUE)
  data <- data.frame(asunto = c("Breve", paste(rep(
    "INVITACIÓN A INVESTIGACIÓN Y TRANSFERENCIA TECNOLÓGICA", 3),
    collapse = " ")), stringsAsFactors = FALSE)
  issues <- .quipu_internal(".certificate_layout_issues")(
    data, list(element), background, dpi = 72, row_indices = c(7L, 10L))
  expect_true(any(issues$row == 10L & issues$kind == "height"))
  expect_false(any(issues$row == 7L & issues$kind == "height"))
  expect_true(all(issues$element_id == element$id))
  expect_true(all(issues$field == "{{asunto}}"))
  expect_identical(data$asunto[[1L]], "Breve")
})

test_that("auto-height text near page edge is warned without changing it", {
  background <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(1000, 625, "white"), background)
  element <- new_certificate_element("Texto corto", x = 50, y = 99,
    size = 32, text_width = 35, text_height = 0)
  data <- data.frame(asunto = "Cualquiera")
  issues <- .quipu_internal(".certificate_layout_issues")(
    data, list(element), background, dpi = 72)
  expect_true(any(issues$kind == "page"))
  expect_false(any(issues$kind == "height"))
})

test_that("short centered text and non-text objects produce no warnings", {
  background <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(1000, 625, "white"), background)
  elements <- list(
    new_certificate_element("{{nombre}}", x = 50, y = 50,
      size = 20, text_width = 60, text_height = 20),
    new_certificate_element("{{enlace}}", x = 80, y = 80,
      type = "qr", size = 80))
  issues <- .quipu_internal(".certificate_layout_issues")(
    data.frame(nombre = "Ana"), elements, background, dpi = 72)
  expect_equal(nrow(issues), 0L)
  expect_identical(names(issues), c("row", "element_index", "element_id",
    "field", "kind", "line_count", "assigned_pct", "needed_pct",
    "can_widen"))
})

test_that("certificate preflight is confirmation-gated without changing renderers", {
  module <- paste(readLines(system.file("app", "modules", "server",
    "document_generation.R", package = "QuipuDocs"), warn = FALSE),
    collapse = "\n")
  expect_match(module, ".certificate_layout_issues", fixed = TRUE)
  expect_match(module, "showModal(modalDialog(", fixed = TRUE)
  expect_match(module, "input$qp_layout_confirm", fixed = TRUE)
  expect_match(module, ".qp_execute_export(request)", fixed = TRUE)
  expect_match(module, "qp_layout_pending(request)", fixed = TRUE)
})

test_that("height warnings report exact line counts and a safe minimum", {
  background <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(1000, 625, "white"), background)
  element <- new_certificate_element("{{asunto}}", x = 50, y = 50,
    size = 24, text_width = 65, text_height = 2)
  data <- data.frame(asunto = c("Corto", "Primera\nSegunda\nTercera"))
  issues <- .quipu_internal(".certificate_layout_issues")(
    data, list(element), background, dpi = 72, row_indices = c(4L, 9L))
  heights <- issues[issues$kind == "height", ]
  expect_equal(heights$row, c(4L, 9L))
  expect_equal(heights$line_count, c(1L, 3L))
  expect_equal(heights$assigned_pct, c(2, 2))
  expect_true(all(heights$needed_pct > heights$assigned_pct))
  expect_gt(heights$needed_pct[[2L]], heights$needed_pct[[1L]])
  expect_false(heights$can_widen[[1L]])
  expect_true(heights$can_widen[[2L]])
  expect_true(all(heights$needed_pct * 625 / 100 >=
    c(ceiling(24 * 1.8), 2 * ceiling(24 * 1.15) + ceiling(24 * 1.8))))
})

test_that("sufficient fixed height and auto height do not generate warnings", {
  background <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(1000, 625, "white"), background)
  for (box_height in c(0, 45)) {
    element <- new_certificate_element("{{asunto}}", x = 50, y = 50,
      size = 24, text_width = 65, text_height = box_height)
    issues <- .quipu_internal(".certificate_layout_issues")(
      data.frame(asunto = "Primera\nSegunda\nTercera"),
      list(element), background, dpi = 72)
    expect_equal(nrow(issues), 0L)
  }
})

test_that("narrower text boxes need more lines without changing export", {
  background <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(1000, 625, "white"), background)
  value <- paste(rep("INVITACION AL DESARROLLO TERRITORIAL", 3), collapse = " ")
  elements <- list(
    new_certificate_element("{{asunto}}", x = 50, y = 50,
      size = 24, text_width = 24, text_height = 2),
    new_certificate_element("{{asunto}}", x = 50, y = 50,
      size = 24, text_width = 85, text_height = 2))
  issues <- .quipu_internal(".certificate_layout_issues")(
    data.frame(asunto = value), elements, background, dpi = 72)
  narrow <- issues[issues$kind == "height" & issues$element_index == 1L, ]
  wide <- issues[issues$kind == "height" & issues$element_index == 2L, ]
  expect_equal(nrow(narrow), 1L)
  expect_equal(nrow(wide), 1L)
  expect_gt(narrow$line_count, wide$line_count)
  expect_gt(narrow$needed_pct, wide$needed_pct)
})

test_that("layout warnings are concise, bilingual and correctly pluralized", {
  en <- QuipuDocs::translate_quipu("ui.generation.layout_height_detail", "en",
    3L, "10", "14")
  es <- QuipuDocs::translate_quipu("ui.generation.layout_height_detail", "es",
    3L, "10", "14")
  expect_identical(en, "3 lines. Height: 10%. Required: 14%.")
  expect_identical(es, "3 líneas. Altura: 10 %. Necesaria: 14 %.")
  assigned_one <- sprintf("%.1f", 10.9578)
  assigned_three <- sprintf("%.1f", 10.0382)
  required_one <- sprintf("%.1f", 14.3)
  required_three <- sprintf("%.1f", 14.0)
  expect_identical(assigned_one, "11.0")
  expect_identical(assigned_three, "10.0")
  expect_identical(required_one, "14.3")
  expect_identical(required_three, "14.0")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_height_one", "en",
      assigned_one, required_one),
    "1 line. Height: 11.0%. Required: 14.3%.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_height_one", "es",
      assigned_one, required_one),
    "1 línea. Altura: 11.0 %. Necesaria: 14.3 %.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_height_detail", "en",
      3L, assigned_three, required_three),
    "3 lines. Height: 10.0%. Required: 14.0%.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_height_detail", "es",
      3L, assigned_three, required_three),
    "3 líneas. Altura: 10.0 %. Necesaria: 14.0 %.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_height_one", "en", "8", "9"),
    "1 line. Height: 8%. Required: 9%.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_height_one", "es", "8", "9"),
    "1 línea. Altura: 8 %. Necesaria: 9 %.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_intro", "en", 7L),
    "7 potential layout issues found. You can still export.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_intro", "es", 7L),
    "Se detectaron 7 posibles problemas de distribución. La exportación puede continuar.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_intro_one", "en"),
    "1 potential layout issue found. You can still export.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_intro_one", "es"),
    "Se detectó 1 posible problema de distribución. La exportación puede continuar.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_page", "en"),
    "text extends beyond the page.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_page", "es"),
    "el texto supera los límites de la página.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_item", "en",
      1L, 5L, "{{capacitacion}}", en),
    "Row 1 · Object 5 ({{capacitacion}}): 3 lines. Height: 10%. Required: 14%.")
  expect_identical(
    QuipuDocs::translate_quipu("ui.generation.layout_item", "es",
      1L, 5L, "{{capacitacion}}", es),
    "Fila 1 · Objeto 5 ({{capacitacion}}): 3 líneas. Altura: 10 %. Necesaria: 14 %.")
  module <- paste(readLines(system.file("app", "modules", "server",
    "document_generation.R", package = "QuipuDocs"), warn = FALSE),
    collapse = "\n")
  expect_match(module, "issue$line_count", fixed = TRUE)
  expect_match(module, "ui.generation.layout_height_one", fixed = TRUE)
  expect_match(module, "ui.generation.layout_intro_one", fixed = TRUE)
  expect_match(module, 'sprintf("%.1f", issue$assigned_pct)', fixed = TRUE)
  expect_match(module, 'sprintf("%.1f", issue$needed_pct)', fixed = TRUE)
  expect_false(grepl("ui.generation.layout_widen_hint", module, fixed = TRUE))
})
