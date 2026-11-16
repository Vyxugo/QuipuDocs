# Fase 6: altura de las páginas sin modificar la lógica de los módulos.

.leer_altura_quetest <- function(ruta) {
  archivo <- system.file("app", ruta, package = "quipu", mustWork = TRUE)
  paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("DATA estira ambos paneles en escritorio sin fijar altura de filas", {
  css <- .leer_altura_quetest(file.path("www", "quipu.css"))
  expect_match(css, ".qp-data-page > .bslib-grid {", fixed = TRUE)
  expect_match(css, "min-height: calc(100dvh", fixed = TRUE)
  expect_match(css, ".qp-data-page .qp-data-import,", fixed = TRUE)
  expect_match(css, ".qp-data-page .qp-data-preview { align-self: stretch; }", fixed = TRUE)
  expect_match(css, "@media (max-width: 980px)", fixed = TRUE)
})

test_that("HELP rellena la altura y los estudios mantienen su desplazamiento", {
  css <- .leer_altura_quetest(file.path("www", "quipu.css"))
  ui <- .leer_altura_quetest("ui.R")
  expect_match(ui, 'bslib::card(class = "qp-help-card",', fixed = TRUE)
  expect_match(css, ".qp-help-card {", fixed = TRUE)
  expect_match(css, "@media (max-width: 980px)", fixed = TRUE)
  expect_match(css, "body.ch-studio-word-active .ch-word-workspace {", fixed = TRUE)
  expect_match(css, "body.ch-studio-image-active .ch-studio {", fixed = TRUE)
  expect_match(ui, 'uiOutput("vista_ui")', fixed = TRUE)
  expect_match(ui, 'DT::DTOutput("tabla")', fixed = TRUE)
  expect_match(ui, 'DT::DTOutput("tabla_manual")', fixed = TRUE)
})
