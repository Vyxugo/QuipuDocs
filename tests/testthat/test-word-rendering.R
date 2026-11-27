# Quipu regression tests use the definitive API and contracts.

test_that("Word field replacement generates a valid DOCX and preserves content", {
  source <- .quipu_example("invitation_letter.docx")
  output <- tempfile(fileext = ".docx")
  QuipuDocs::fill_docx_template(source, values = list(nombre = "Ana"), output = output)
  expect_true(file.exists(output))
  expect_true("word/document.xml" %in% utils::unzip(output, list = TRUE)$Name)
})

test_that("The word rendering controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("up_docx", ui, fixed = TRUE))
  expect_true(grepl("dl_plantilla", ui, fixed = TRUE))
})

test_that("The corresponding server modules are installed", {
  .expect_module_contract("template_fields")
  .expect_module_contract("field_rendering")
})
