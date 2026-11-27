# Quipu regression tests use the definitive API and contracts.

test_that("Batch export validates requested formats before writing", {
  validate <- .quipu_internal(".batch_validate_formats")
  expect_error(validate(c("exe"), "docx"))
  expect_error(validate(c("docx"), "image"))
})

test_that("Word batch output returns per-row files with no unexpected errors", {
  skip_if_not_installed("zip")
  records <- data.frame(name = c("Ana", "Luis"), stringsAsFactors = FALSE)
  output <- tempfile("quipu_batch_")
  result <- QuipuDocs::generate_batch(records, .quipu_example("invitation_letter.docx"),
                                  output_dir = output, formats = "docx")
  expect_equal(length(result$files), 2L)
  expect_true(all(file.exists(result$files)))
  expect_equal(nrow(result$errors), 0L)
})
