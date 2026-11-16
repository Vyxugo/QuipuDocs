# Fase 6, Entrega 6: ayuda consultable sin modificar los canales Shiny.
.leer_fase66 <- function(ruta) {
  app <- system.file("app", package = "quipu", mustWork = TRUE)
  paste(readLines(file.path(app, ruta), warn = FALSE, encoding = "UTF-8"),
        collapse = "\n")
}

test_that("Help conserva su panel y organiza las instrucciones por secciones", {
  ui <- .leer_fase66("ui.R")
  expect_match(ui, 'value = "help"', fixed = TRUE)
  expect_match(ui, 'bslib::card(class = "qp-help-card",', fixed = TRUE)
  for (id in c("qp-help-steps", "qp-help-modes", "qp-help-faq", "qp-help-troubleshoot")) {
    expect_match(ui, paste0('id = "', id, '"'), fixed = TRUE)
    expect_match(ui, paste0('href = "#', id, '"'), fixed = TRUE)
  }
  expect_match(ui, 'tags$details(', fixed = TRUE)
  expect_match(ui, 'tags$summary(', fixed = TRUE)
  expect_match(ui, 'Google Sheets', fixed = TRUE)
  expect_match(ui, 'PDF conversion', fixed = TRUE)
  expect_match(ui, 'Test mode', fixed = TRUE)
})

test_that("La nueva ayuda no replica IDs ni sustituye la interfaz del editor", {
  ui <- .leer_fase66("ui.R")
  for (id in c('fileInput("up_docx"', 'fileInput("up_img"',
               'checkboxGroupInput("formatos"', 'id = "ch_studio_export_card"',
               'DT::DTOutput("tabla")', 'DT::DTOutput("tabla_manual")')) {
    expect_match(ui, id, fixed = TRUE)
  }
  expect_false(grepl('input = "qp-help-', ui, fixed = TRUE))
})

test_that("Ayuda usa solo SVG ya presentes y tiene diseño adaptable", {
  ui <- .leer_fase66("ui.R")
  css <- .leer_fase66(file.path("www", "quipu.css"))
  ini <- regexpr('# Help — Fase 6, entrega 6:', ui, fixed = TRUE)[1]
  fin <- regexpr('bslib::nav_spacer()', ui, fixed = TRUE)[1]
  expect_true(ini > 0 && fin > ini)
  fragmento <- substr(ui, ini, fin - 1)
  coincidencias <- regmatches(fragmento,
    gregexpr('icono_quipu\\("[a-z0-9-]+"\\)', fragmento))[[1]]
  iconos <- unique(sub('^icono_quipu\\("([a-z0-9-]+)"\\)$', '\\1', coincidencias))
  app <- system.file("app", package = "quipu", mustWork = TRUE)
  for (nombre in iconos) {
    expect_true(file.exists(file.path(app, "www", "iconos", paste0(nombre, ".svg"))),
                info = paste("Falta icono", nombre))
  }
  expect_match(css, ".qp-help-steps {", fixed = TRUE)
  expect_match(css, ".qp-help-modes {", fixed = TRUE)
  expect_match(css, "@media (max-width:850px)", fixed = TRUE)
  expect_match(css, "@media (max-width:520px)", fixed = TRUE)
})
