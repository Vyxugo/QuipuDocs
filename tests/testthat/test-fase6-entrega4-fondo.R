# Regresión visual de la raíz: altura completa y un solo fondo.

.leer_fondo_quipu <- function() {
  archivo <- system.file("app", "www", "quipu.css",
                         package = "quipu", mustWork = TRUE)
  paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"),
        collapse = "\n")
}

test_that("la raiz y el cuerpo llegan al borde inferior de la ventana", {
  css <- .leer_fondo_quipu()
  expect_match(css, "html {", fixed = TRUE)
  expect_match(css, "min-height:100dvh;", fixed = TRUE)
  expect_match(css, "body.bslib-page-navbar {", fixed = TRUE)
  expect_match(css, "body.bslib-page-navbar > .container-fluid {", fixed = TRUE)
  expect_match(css, "min-height:calc(100dvh - var(--qp-navbar-height, 48px));",
               fixed = TRUE)
})

test_that("el fondo global es uniforme y no utiliza el degradado anterior", {
  css <- .leer_fondo_quipu()
  expect_match(css, "background:var(--qp-plata);", fixed = TRUE)
  expect_match(css, "background-image:none;", fixed = TRUE)
  expect_false(grepl("background:linear-gradient(", css, fixed = TRUE))
})

test_that("conservamos las zonas y el alto adaptable de la entrega 4", {
  css <- .leer_fondo_quipu()
  expect_match(css, ".qp-data-page > .bslib-grid {", fixed = TRUE)
  expect_match(css, ".qp-help-card {", fixed = TRUE)
  expect_match(css, "body.ch-studio-word-active .ch-word-workspace {", fixed = TRUE)
  expect_match(css, "body.ch-studio-image-active .ch-studio {", fixed = TRUE)
  expect_match(css, "body.bslib-page-navbar > nav.navbar {", fixed = TRUE)
})
