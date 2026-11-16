# Fase 6: consistencia visual y comportamiento adaptable

.leer_estilos_quipu <- function() {
  archivo <- system.file("app", "www", "quipu.css", package = "quipu")
  expect_true(nzchar(archivo))
  paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

.leer_interfaz_quipu <- function() {
  archivo <- system.file("app", "ui.R", package = "quipu")
  expect_true(nzchar(archivo))
  paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("los ocho colores de Quipu siguen centralizados", {
  css <- .leer_estilos_quipu()
  colores <- c("--qp-oro: #D6A52C", "--qp-plata: #F2EFE6",
               "--qp-rojo: #A32929", "--qp-azul: #286A8A",
               "--qp-celeste: #78B8CC", "--qp-negro: #211F1C",
               "--qp-gris: #858585", "--qp-carmesi: #801B36")
  for (color in colores) expect_true(grepl(color, css, fixed = TRUE))
  expect_true(grepl("--qp-borde-ui", css, fixed = TRUE))
  expect_true(grepl("--qp-foco", css, fixed = TRUE))
})

test_that("los controles proporcionan estados visuales diferenciados", {
  css <- .leer_estilos_quipu()
  reglas <- c(".btn:disabled", ".btn-primary:active", ".btn-success:active",
              ".form-check-input:checked", ".selectize-control.single",
              ":focus-visible", ".ch-studio-tab", ".ch-word-tab",
              ".shiny-notification-error", ".shiny-notification-warning",
              ".alert-success", ".dataTables_paginate", "overflow-x:auto !important")
  for (regla in reglas) expect_true(grepl(regla, css, fixed = TRUE))
})

test_that("la interfaz admite pantallas pequeñas sin ocultar el visor", {
  css <- .leer_estilos_quipu()
  reglas <- c("@media (max-width:1100px)", "@media (max-width:900px)",
              "@media (max-width:700px)", "@media (max-width:480px)",
              "@media (prefers-reduced-motion:reduce)",
              ".ch-word-workspace", ".ch-studio-viewport", ".ch-studio-formatbar",
              ".ch-word-quick-actions", ".ch-data-table-area",
              "body.ch-studio-image-active .ch-studio-export.is-studio-drawer")
  for (regla in reglas) expect_true(grepl(regla, css, fixed = TRUE))
})

test_that("se conservan los identificadores y recursos de Quipu", {
  ui <- .leer_interfaz_quipu()
  for (identificador in c('id = "nav"', 'radioButtons("tipo"',
                          'fileInput("up_docx"', 'uiOutput("vista_ui")',
                          'id = "studio_canvas"', 'id = "ch_studio_export_card"',
                          'src = "quipu.js"', 'src = "quipu-studio.js"',
                          'href = "quipu.css"', 'window_title = "Quipu"'))
    expect_true(grepl(identificador, ui, fixed = TRUE))
})
