# Quipu regression tests use the definitive API and contracts.

test_that("Google errors are localized by stable condition keys", {
  key <- "errors.invalid_language"
  english <- QuipuDocs::translate_quipu(key, language = "en")
  spanish <- QuipuDocs::translate_quipu(key, language = "es")
  expect_type(english, "character")
  expect_type(spanish, "character")
  expect_false(identical(english, spanish))
})
