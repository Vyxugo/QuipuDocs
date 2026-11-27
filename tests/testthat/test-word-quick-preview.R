# Quipu regression tests use the definitive API and contracts.

test_that("Word quick preview exposes text for a valid DOCX", {
  paragraphs <- QuipuDocs::extract_docx_paragraphs(.quipu_example("invitation_letter.docx"))
  expect_true(length(paragraphs) > 0L)
})
