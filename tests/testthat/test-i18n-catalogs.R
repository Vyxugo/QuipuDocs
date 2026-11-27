test_that("All published translation keys are available in both languages", {
  for (key in c("errors.invalid_language", "errors.design_conflict",
                "ui.browser.pdf_preview_failed")) {
    expect_type(QuipuDocs::translate_quipu(key, "en"), "character")
    expect_type(QuipuDocs::translate_quipu(key, "es"), "character")
  }
})

test_that("English and Spanish catalogues contain exactly the same nonempty keys", {
  en <- jsonlite::fromJSON(.quipu_app_file("i18n", "en.json"), simplifyVector = TRUE)
  es <- jsonlite::fromJSON(.quipu_app_file("i18n", "es.json"), simplifyVector = TRUE)
  expect_setequal(names(en), names(es))
  expect_true(all(nzchar(unlist(en, use.names = FALSE))))
  expect_true(all(nzchar(unlist(es, use.names = FALSE))))
})

test_that("Structured Quipu errors retain keys for per-session localization", {
  issue <- tryCatch(QuipuDocs::abort_quipu("errors.invalid_language"), error = identity)
  expect_true(inherits(issue, "quipu_condition"))
  expect_identical(issue$key, "errors.invalid_language")
  spanish <- QuipuDocs::format_quipu_condition(issue, language = "es")
  expect_type(spanish, "character")
  expect_true(nzchar(spanish))
})
