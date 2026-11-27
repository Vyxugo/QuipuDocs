# Quipu regression tests use the definitive API and contracts.

test_that("DOCX templates expose normalized field names", {
  fields <- QuipuDocs::get_template_fields(.quipu_example("invitation_letter.docx"))
  expect_true(is.character(fields))
  expect_true("nombre" %in% fields)
  expect_false(anyDuplicated(fields) > 0L)
})

test_that("DOCX fields can be identified in embedded Word templates", {
  template <- .quipu_example("invitation_letter.docx")
  fields <- QuipuDocs::get_template_fields(template)
  expect_true("nombre" %in% fields)
  expect_true(length(fields) >= 4L)
})
