# Regression tests for the compact DATA workflow. No document engine changes.

read_data_module <- function(filename) {
  path <- system.file("app", filename, package = "quipu")
  stopifnot(nzchar(path))
  paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("DATA keeps the existing upload and manual table bindings", {
  ui <- read_data_module("ui.R")
  for (id in c("origen", "archivo", "url", "google_login_ui", "pegado", "hojas_selector_ui",
               "man_cols", "man_crear", "man_campos", "man_fila_add",
               "man_fila_del", "cargar", "tabla", "tabla_manual",
               "ej_oficios", "ej_certs", "msg_datos")) {
    expect_true(grepl(paste0('"', id, '"'), ui, fixed = TRUE),
      info = paste("Missing original input or output:", id))
  }
  expect_match(ui, 'class = "ch-data-page qp-data-page"', fixed = TRUE)
  expect_match(ui, 'col_widths = c(3, 9)', fixed = TRUE)
  expect_match(ui, 'uiOutput("continuar_datos")', fixed = TRUE)
  hojas <- read_data_module(file.path("modulos", "servidor", "hojas_fuentes.R"))
  expect_match(hojas, 'selectInput("hoja"', fixed = TRUE)
  expect_match(hojas, 'textInput("hoja"', fixed = TRUE)
  expect_match(ui, 'uiOutput("datos_error")', fixed = TRUE)
})

test_that("Load Data and the examples stay on DATA until explicitly continuing", {
  server <- .codigo_servidor_modular()
  import <- strsplit(server, '  observeEvent(input$cargar, {', fixed = TRUE)[[1L]][2L]
  import <- strsplit(import, '  cargar_modulo_servidor("datos_vista")',
    fixed = TRUE)[[1L]][1L]
  # Navigation appears only in the explicitly activated Continue handler.
  expect_match(import, 'observeEvent(input$ej_oficios', fixed = TRUE)
  expect_match(import, 'observeEvent(input$ej_certs', fixed = TRUE)
  expect_match(import, 'observeEvent(input$ir_plantilla', fixed = TRUE)
  expect_match(import, 'S(rv$datos)', fixed = TRUE)
  expect_match(import, 'updateTabsetPanel(session, "nav", selected = "template")',
    fixed = TRUE) # This call exists only inside the explicit continue handler.
  expect_equal(length(gregexpr('updateTabsetPanel(session, "nav", selected = "template")',
                              import, fixed = TRUE)[[1L]]), 1L)
})

test_that("table keeps embedded-picture metadata and a compact horizontal preview", {
  server <- read_data_module(file.path("modulos", "servidor", "datos_vista.R"))
  expect_match(server, 'attr(tabla, "chasqui_embedded_images")', fixed = TRUE)
  expect_match(server, 'scrollX = TRUE, scrollY = "54vh"', fixed = TRUE)
  expect_match(server, 'scrollCollapse = TRUE', fixed = TRUE)
  js <- read_data_module(file.path('www', 'quipu.js'))
  expect_match(js, 'ch-data-table-area table.dataTable tbody td', fixed = TRUE)
  expect_match(server, 'output$msg_datos <- renderUI', fixed = TRUE)
  expect_match(server, 'output$datos_error <- renderUI', fixed = TRUE)
  expect_match(server, 'output$continuar_datos <- renderUI', fixed = TRUE)
})
