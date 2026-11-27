test_that("Word preview replaces fields after a column mapping changes", {
  template <- test_path("fixtures", "word_qr_shape.docx")
  fields <- QuipuDocs::get_template_fields(template)
  expect_true(all(c("fecha", "expediente") %in% fields))
  records <- data.frame(fecha = "2026-10-13", expediente = "EXP-2026-079",
                        stringsAsFactors = FALSE)
  mapping <- stats::setNames(lapply(fields, function(field) {
    list(origin = "manual", value = "")
  }), fields)
  mapping$fecha <- list(origin = "column", value = "fecha")
  mapping$expediente <- list(origin = "column", value = "expediente")

  render <- function(source) {
    mapping$fecha <- list(origin = "column", value = source)
    data <- QuipuDocs::apply_field_mapping(records, fields, mapping)
    values <- QuipuDocs::row_values(data, 1L)
    document <- tempfile(fileext = ".docx")
    QuipuDocs::fill_docx_template(template, values, document,
      render_as = stats::setNames(rep("text", length(fields)), fields),
      preserve_unassigned = setdiff(fields, c("fecha", "expediente")))
    paste(QuipuDocs::extract_docx_paragraphs(document), collapse = "\n")
  }

  first <- render("fecha")
  second <- render("expediente")
  expect_match(first, "2026-10-13", fixed = TRUE)
  expect_match(second, "EXP-2026-079", fixed = TRUE)
  expect_false(grepl("{{fecha}}", second, fixed = TRUE))
})

test_that("Word preview errors distinguish generation from viewer loading", {
  code <- .quipu_app_text("modules", "server", "pdf_preview.R")
  expect_match(code, "timeout_seconds = max(30", fixed = TRUE)
  expect_match(code, "Quipu Word preview (", fixed = TRUE)
  browser <- .quipu_app_text("www", "quipu-pdf.js")
  expect_match(browser, "ui.browser.pdf_preview_update_failed", fixed = TRUE)
  expect_match(.quipu_app_text("server.R"),
               "ui.browser.pdf_preview_update_failed", fixed = TRUE)
})
