# Quipu regression tests use the definitive API and contracts.

test_that("Document preview preserves a separate rendering API", {
  expect_true(is.function(QuipuDocs::render_docx_html_preview))
  expect_true(is.function(QuipuDocs::create_docx_preview))
  expect_error(QuipuDocs::create_docx_preview("missing.docx", list()))
})
