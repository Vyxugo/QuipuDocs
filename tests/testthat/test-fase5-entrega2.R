# Fase 5 — Entrega 2: documentación y compatibilidad de identidad.

.leer_documento_fase5e2 <- function(nombre) {
  archivo <- testthat::test_path("..", "..", nombre)
  paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("las guías actuales usan el nombre Quipu", {
  readme <- .leer_documento_fase5e2("README.md")
  expect_match(readme, "# Quipu", fixed = TRUE)
  expect_match(readme, 'pkgload::load_all(".")', fixed = TRUE)
  expect_match(readme, "quipu()", fixed = TRUE)
  expect_false(grepl("library(chasqui)", readme, fixed = TRUE))
  expect_match(.leer_documento_fase5e2("NEWS.md"),
    "# quipu 0.3.0.9004", fixed = TRUE)
})

test_that("el README documenta los nombres públicos de Quipu", {
  readme <- .leer_documento_fase5e2("README.md")
  expect_match(readme, "quipu_ejemplos()", fixed = TRUE)
  expect_match(readme, "quipu()", fixed = TRUE)
  expect_match(readme, "identificadores", fixed = TRUE)
  expect_false(grepl("chasqui_ejemplos()", readme, fixed = TRUE))
  expect_false(grepl("chasqui()", readme, fixed = TRUE))
})

test_that("las guías y pkgdown enlazan al repositorio vigente de Quipu", {
  sitio <- .leer_documento_fase5e2(file.path("pkgdown", "_pkgdown.yml"))
  readme <- .leer_documento_fase5e2("README.md")
  expect_match(sitio, "title: Quipu", fixed = TRUE)
  expect_match(sitio, "github.com/Vyxugo/quipu", fixed = TRUE)
  expect_match(readme, "github.com/Vyxugo/quipu", fixed = TRUE)
  expect_false(grepl("Repositorio histórico", readme, fixed = TRUE))
})

test_that("documentación y código coinciden para la API experimental", {
  fuente <- .leer_documento_fase5e2(file.path("R", "datos_sheets_imagenes.R"))
  manual <- .leer_documento_fase5e2(file.path("man", "leer_imagenes_sheets.Rd"))
  expect_match(fuente, "public Quipu Shiny workflow", fixed = TRUE)
  expect_match(manual, "public Quipu Shiny workflow", fixed = TRUE)
})

test_that("persisten los recursos y la API heredada", {
  exports <- getNamespaceExports("quipu")
  expect_true(all(c("quipu", "chasqui", "chasqui_ejemplos") %in% exports))
  app <- system.file("app", package = "quipu")
  expect_true(file.exists(file.path(app, "www", "quipu.css")))
  expect_true(file.exists(file.path(app, "www", "quipu.js")))
  expect_s3_class(quipu(ejecutar = FALSE), "shiny.appobj")
  expect_s3_class(chasqui(ejecutar = FALSE), "shiny.appobj")
})
