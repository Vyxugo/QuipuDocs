# Verificaciones estructurales de la quinta entrega de Quipu

.modulos_entrega5 <- c("datos_vista", "certificados_formato")

.leer_archivo_entrega5 <- function(...) {
  ruta <- system.file("app", ..., package = "quipu", mustWork = TRUE)
  paste(readLines(ruta, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("los dos módulos existen y tienen sintaxis válida", {
  for (nombre in .modulos_entrega5) {
    archivo <- system.file("app", "modulos", "servidor",
      paste0(nombre, ".R"), package = "quipu", mustWork = TRUE)
    expect_true(file.exists(archivo), info = nombre)
    expect_silent(parse(archivo))
    lineas <- readLines(archivo, warn = FALSE, encoding = "UTF-8")
    expect_false(any(grepl("^[[:space:]]*#[[:space:]]*[-=]{5,}", lineas)))
  }
})

test_that("los módulos conservan el orden de observadores de Shiny", {
  server <- .leer_archivo_entrega5("server.R")
  posicion <- function(texto) {
    coincidencias <- gregexpr(texto, server, fixed = TRUE)[[1L]]
    expect_length(coincidencias, 1L)
    expect_gt(coincidencias[[1L]], 0L)
    coincidencias[[1L]]
  }
  expect_lt(posicion('observeEvent(input$ir_plantilla, {'),
    posicion('cargar_modulo_servidor("datos_vista")'))
  expect_lt(posicion('cargar_modulo_servidor("datos_vista")'),
    posicion('cargar_modulo_servidor("datos_manuales")'))
  expect_lt(posicion('observeEvent(list(input$el_tipo,'),
    posicion('cargar_modulo_servidor("certificados_formato")'))
  expect_lt(posicion('cargar_modulo_servidor("certificados_formato")'),
    posicion('observeEvent(input$studio_action, {'))
})

test_that("los controles de datos se registran una sola vez", {
  server <- .leer_archivo_entrega5("server.R")
  datos <- .leer_archivo_entrega5("modulos", "servidor", "datos_vista.R")
  for (id in c("continuar_datos", "datos_error", "tabla", "msg_datos", "txt_cargar")) {
    expected <- paste0("output$", id, " <- ")
    expect_false(grepl(expected, server, fixed = TRUE))
    expect_match(datos, expected, fixed = TRUE)
  }
  expect_match(datos, 'updateNumericInput(session, "fila_prev_word"', fixed = TRUE)
  expect_match(datos, 'attr(tabla, "chasqui_embedded_images")', fixed = TRUE)
})

test_that("la edición de texto del certificado mantiene validación y ACK", {
  server <- .leer_archivo_entrega5("server.R")
  formato <- .leer_archivo_entrega5("modulos", "servidor", "certificados_formato.R")
  expect_false(grepl("observeEvent(input$studio_text_action, {", server, fixed = TRUE))
  expect_false(grepl("observeEvent(input$studio_format_action, {", server, fixed = TRUE))
  expect_match(formato, "quipu:::.studio_formato_seguro", fixed = TRUE)
  expect_match(formato, "quipu:::.studio_texto_directo", fixed = TRUE)
  expect_match(formato, 'session$sendCustomMessage("chasqui_studio_text_ack", result)', fixed = TRUE)
  expect_match(formato, 'freezeReactiveValue(input, "el_texto")', fixed = TRUE)
})
