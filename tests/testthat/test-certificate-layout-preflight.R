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
    "field", "kind"))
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
