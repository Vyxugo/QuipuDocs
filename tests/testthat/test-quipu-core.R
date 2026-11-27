# Quipu regression tests use the definitive API and contracts.

test_that("Core field processing and row mapping use the new English API", {
  expect_identical(QuipuDocs::normalize_field_name("Institución"), "institucion")
  expect_identical(QuipuDocs::format_date("2026-10-13", language = "es"),
                   "13 de octubre de 2026")
  expect_identical(QuipuDocs::extract_text_fields("{{ Nombre }} and {{cargo}}"),
                   c("nombre", "cargo"))
  expect_identical(QuipuDocs::fill_text_template("Hello {{Name}}", list(name = "Ana")),
                   "Hello Ana")
  expect_identical(.quipu_internal("make_unique_names")(c("a", "a", "a_2", "a")),
                   c("a", "a_2", "a_2_2", "a_3"))
})

test_that("Dates render in both locales with no OS locale dependency", {
  expect_identical(QuipuDocs::format_date("2026-10-13", language = "en"), "October 13, 2026")
  expect_identical(QuipuDocs::format_date("2026-10-13", style = "short", language = "es"), "13/10/2026")
  expect_error(QuipuDocs::format_date("2026-31-12", language = "es"))
})

test_that("Template substitution rejects ambiguous replacement names and non-scalar values", {
  expect_error(QuipuDocs::fill_text_template("{{name}}", list(Name = "Ana", name = "Luis")))
  expect_error(QuipuDocs::fill_text_template("{{name}}", list(name = c("Ana", "Luis"))))
  expect_identical(QuipuDocs::fill_text_template("{{missing}}", list()), "")
})

test_that("Filename sanitization rejects unsafe characters and reserved device names", {
  sanitize <- .quipu_internal("sanitize_filename")
  expect_false(grepl("/", sanitize("A/B"), fixed = TRUE))
  expect_false(grepl("\\\\", sanitize("A\\\\B"), fixed = TRUE))
  expect_true(startsWith(sanitize("CON"), "_"))
})

test_that("QR field identification accepts normalized prefixes only", {
  expect_identical(QuipuDocs::is_qr_field(c("qr", "QR Web", "name", "squared")),
                   c(TRUE, TRUE, FALSE, FALSE))
})

test_that("QR generation rejects invalid inputs before writing to disk", {
  expect_error(QuipuDocs::generate_qr(""))
  expect_error(QuipuDocs::generate_qr("value", size = 0))
  expect_error(QuipuDocs::generate_qr("value", margin = -1))
})
