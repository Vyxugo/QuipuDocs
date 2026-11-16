# Pruebas de identidad principal de Quipu - Fase 6, Entrega 1

.leer_identidad_quipu <- function(ruta) {
  archivo <- system.file("app", ruta, package = "quipu")
  expect_true(nzchar(archivo))
  paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("la marca y el título del navegador identifican a Quipu", {
  ui <- .leer_identidad_quipu("ui.R")
  expect_match(ui, '"QUIPU"', fixed = TRUE)
  expect_match(ui, 'window_title = "Quipu"', fixed = TRUE)
  expect_match(ui, '"Quipu Studio"', fixed = TRUE)
  expect_false(grepl('"CHASQUI"', ui, fixed = TRUE))
  expect_false(grepl('"Chasqui Studio"', ui, fixed = TRUE))
  expect_match(ui, '"quipu.png"', fixed = TRUE)
  expect_match(ui, 'href = "quipu.css"', fixed = TRUE)
  expect_match(ui, 'src = "quipu.js"', fixed = TRUE)
  expect_match(ui, 'src = "quipu-studio.js"', fixed = TRUE)
})

test_that("el logotipo PNG del usuario está incluido y es válido", {
  archivo <- system.file("app", "www", "quipu.png", package = "quipu")
  expect_true(file.exists(archivo))
  encabezado <- readBin(archivo, "raw", n = 8L)
  expect_identical(as.integer(encabezado), c(137L, 80L, 78L, 71L, 13L, 10L, 26L, 10L))
  ui <- .leer_identidad_quipu("ui.R")
  expect_match(ui, 'src = "quipu.png"', fixed = TRUE)
  expect_match(ui, 'href = "quipu.png"', fixed = TRUE)
})

test_that("la paleta institucional se centraliza en CSS y en el tema", {
  css <- .leer_identidad_quipu(file.path("www", "quipu.css"))
  for (hex in c("#D6A52C", "#F2EFE6", "#A32929", "#286A8A",
                "#78B8CC", "#211F1C", "#858585", "#801B36"))
    expect_true(grepl(hex, css, fixed = TRUE))
  tema <- .leer_identidad_quipu(file.path("modulos", "componentes_ui.R"))
  expect_match(tema, 'primary = "#286A8A"', fixed = TRUE)
  expect_match(tema, 'warning = "#D6A52C"', fixed = TRUE)
  expect_match(css, 'color:var(--qp-negro);', fixed = TRUE)
})

test_that("los canales reactivos y los enlaces históricos se conservan", {
  ui <- .leer_identidad_quipu("ui.R")
  server <- .leer_identidad_quipu("server.R")
  js <- .leer_identidad_quipu(file.path("www", "quipu-pdf.js"))
  expect_match(ui, '"https://github.com/Vyxugo/quipu"', fixed = TRUE)
  expect_match(ui, 'icon("github"), " REPOSITORIO"', fixed = TRUE)
  expect_match(server, '"quipu_preview_pdf", preview_files', fixed = TRUE)
  expect_match(js, 'chasqui_preview_load', fixed = TRUE)
  expect_match(ui, 'id = "nav"', fixed = TRUE)
  expect_match(ui, 'radioButtons("tipo"', fixed = TRUE)
  expect_identical(formals(quipu)$launch.browser, TRUE)
  expect_identical(formals(chasqui)$launch.browser, TRUE)
})
