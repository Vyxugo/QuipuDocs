# Fase 7 E4: prevención de una vista PDF vacía al reemplazar plantillas.
test_that("el visor Word conserva su DOM al reemplazar un DOCX", {
  app <- system.file("app", package = "quipu")
  expect_true(nzchar(app))
  source_code <- paste(readLines(file.path(app, "modulos", "servidor",
                                          "configuracion_pdf.R"), warn = FALSE), collapse = "\n")
  expect_false(grepl("if (is.null(rv$plantilla))", source_code, fixed = TRUE))
  expect_match(source_code, "chasqui_pdf_viewer", fixed = TRUE)
  expect_match(source_code, "chasqui_preview_empty", fixed = TRUE)
})

test_that("el visor recupera solicitudes tempranas y evita el destroy incorrecto", {
  app <- system.file("app", package = "quipu")
  js <- paste(readLines(file.path(app, "www", "quipu-pdf.js"), warn = FALSE), collapse = "\n")
  expect_match(js, "typeof value.destroy !== 'function'", fixed = TRUE)
  expect_match(js, "state.desiredUrl", fixed = TRUE)
  expect_match(js, "MutationObserver", fixed = TRUE)
  expect_match(js, "requestPreview(msg.url)", fixed = TRUE)
  expect_false(grepl("previous.destroy().catch", js, fixed = TRUE))
})

test_that("el paquete conserva la compatibilidad y ofrece quipu_ejemplos", {
  expect_true("quipu_ejemplos" %in% getNamespaceExports("quipu"))
  expect_identical(quipu_ejemplos(), chasqui_ejemplos())
})
