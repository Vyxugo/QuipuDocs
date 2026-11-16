# Verificación de la modularización del servidor Shiny

.modulos_entrega6 <- c("google_autenticacion", "datos_importacion",
  "configuracion_pdf", "previsualizacion_pdf", "previsualizacion_certificados")

.codigo_modulo_entrega6 <- function(nombre) {
  archivo <- system.file("app", "modulos", "servidor", paste0(nombre, ".R"),
    package = "quipu", mustWork = TRUE)
  paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("los cinco módulos existen y se pueden analizar", {
  for (nombre in .modulos_entrega6) {
    archivo <- system.file("app", "modulos", "servidor", paste0(nombre, ".R"),
      package = "quipu", mustWork = TRUE)
    expect_true(file.exists(archivo), info = nombre)
    expect_silent(parse(archivo))
    expect_false(any(grepl("^[[:space:]]*#[[:space:]]*[-=]{5,}",
      readLines(archivo, warn = FALSE))))
  }
})

test_that("el orden de carga respeta las dependencias reactivas", {
  server <- paste(readLines(system.file("app", "server.R", package = "quipu"),
    warn = FALSE), collapse = "\n")
  posicion <- function(texto) {
    hallazgo <- gregexpr(texto, server, fixed = TRUE)[[1L]]
    expect_length(hallazgo, 1L)
    expect_gt(hallazgo[[1L]], 0L)
    hallazgo[[1L]]
  }
  expect_lt(posicion('cargar_modulo_servidor("auxiliares_sesion")'),
    posicion('cargar_modulo_servidor("google_autenticacion")'))
  expect_lt(posicion('cargar_modulo_servidor("google_autenticacion")'),
    posicion('cargar_modulo_servidor("datos_importacion")'))
  expect_lt(posicion('cargar_modulo_servidor("datos_importacion")'),
    posicion('observeEvent(input$ej_oficios, {'))
  expect_lt(posicion('cargar_modulo_servidor("previsualizacion_valores")'),
    posicion('cargar_modulo_servidor("configuracion_pdf")'))
  expect_lt(posicion('cargar_modulo_servidor("configuracion_pdf")'),
    posicion('cargar_modulo_servidor("previsualizacion_pdf")'))
  expect_lt(posicion('cargar_modulo_servidor("previsualizacion_pdf")'),
    posicion('cargar_modulo_servidor("previsualizacion_certificados")'))
  expect_lt(posicion('cargar_modulo_servidor("previsualizacion_certificados")'),
    posicion('cargar_modulo_servidor("generacion_documentos")'))
})

test_that("OAuth conserva validación de sesión y desconexión segura", {
  auth <- .codigo_modulo_entrega6("google_autenticacion")
  expect_match(auth, "session$isClosed()", fixed = TRUE)
  expect_match(auth, "ch_google_authorize_interactive()", fixed = TRUE)
  expect_match(auth, "ch_google_authorize_cached()", fixed = TRUE)
  expect_match(auth, "googlesheets4::gs4_deauth()", fixed = TRUE)
  expect_match(auth, "if (isTRUE(had_private_data)) rv$datos <- NULL", fixed = TRUE)
})

test_that("la configuración PDF usa dxpdf y no conserva un instalador legado", {
  config <- .codigo_modulo_entrega6("configuracion_pdf")
  expect_match(config, 'detectar_motor_pdf("dxpdf")', fixed = TRUE)
  expect_match(config, 'observeEvent(input$ch_pdf_test, {', fixed = TRUE)
  expect_match(config, 'observeEvent(input$ch_pdf_check, {', fixed = TRUE)
  expect_false(grepl('observeEvent(input$ch_pdf_install_confirm', config, fixed = TRUE))
  expect_false(grepl('LibreOffice', config, fixed = TRUE))
})

test_that("la previsualización conserva el PDF privado y los mensajes de error", {
  visor <- .codigo_modulo_entrega6("previsualizacion_pdf")
  editor <- .codigo_modulo_entrega6("previsualizacion_certificados")
  expect_match(visor, "cached <- identical(preview_files$args, a)", fixed = TRUE)
  expect_match(visor, "candidate <- tempfile(", fixed = TRUE)
  expect_match(visor, "chasqui_preview_error", fixed = TRUE)
  expect_match(editor, 'studio_snapshot <- debounce', fixed = TRUE)
  expect_match(editor, 'chasqui_studio_render', fixed = TRUE)
})

test_that("la reconstrucción de pruebas incluye la lógica de los módulos", {
  codigo <- .codigo_servidor_modular()
  for (texto in c("ch_google_read_auto(input$url", 'motor = "dxpdf"',
    "studio_snapshot <- debounce", "docx_a_pdf(candidate, preview_dir,")) {
    expect_match(codigo, texto, fixed = TRUE)
  }
})
