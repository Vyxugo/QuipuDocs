# Pruebas de estructura de la cuarta entrega de Quipu

.modulos_entrega4 <- c(
  "archivos_sesion", "mapeo_interfaz", "mapeo_valores", "generacion_documentos"
)

.leer_modulo_entrega4 <- function(nombre) {
  archivo <- system.file("app", "modulos", "servidor",
    paste0(nombre, ".R"), package = "quipu", mustWork = TRUE)
  paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("los módulos nuevos existen y tienen sintaxis válida", {
  for (nombre in .modulos_entrega4) {
    archivo <- system.file("app", "modulos", "servidor",
      paste0(nombre, ".R"), package = "quipu", mustWork = TRUE)
    expect_true(file.exists(archivo), info = nombre)
    expect_silent(parse(archivo))
    comentarios <- readLines(archivo, warn = FALSE, encoding = "UTF-8")
    expect_false(any(grepl("^[[:space:]]*#[[:space:]]*[-=]{5,}", comentarios)))
  }
})

test_that("el servidor carga los módulos una sola vez y respeta sus dependencias", {
  archivo <- system.file("app", "server.R", package = "quipu", mustWork = TRUE)
  expect_silent(parse(archivo))
  codigo <- paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"),
    collapse = "\n")
  ubicacion <- function(patron) {
    posiciones <- gregexpr(patron, codigo, fixed = TRUE)[[1L]]
    expect_length(posiciones, 1L)
    expect_gt(posiciones[[1L]], 0L)
    posiciones[[1L]]
  }
  # Los temporales preceden a los módulos que importan plantillas.
  expect_lt(ubicacion('cargar_modulo_servidor("archivos_sesion")'),
    ubicacion('cargar_modulo_servidor("plantillas_entrada")'))
  # El mapeo se prepara antes de cargar o exportar configuraciones.
  expect_lt(ubicacion('cargar_modulo_servidor("mapeo_interfaz")'),
    ubicacion('cargar_modulo_servidor("mapeo_valores")'))
  expect_lt(ubicacion('cargar_modulo_servidor("mapeo_valores")'),
    ubicacion('cargar_modulo_servidor("configuracion_documentos")'))
  # La descarga de resultados requiere la generación por lotes.
  expect_lt(ubicacion('cargar_modulo_servidor("resumen_generacion")'),
    ubicacion('cargar_modulo_servidor("generacion_documentos")'))
  expect_lt(ubicacion('cargar_modulo_servidor("generacion_documentos")'),
    ubicacion('cargar_modulo_servidor("descargas_individuales")'))
})

test_that("se conservan controles, eventos y resultados de generación", {
  archivos <- .leer_modulo_entrega4("archivos_sesion")
  interfaz <- .leer_modulo_entrega4("mapeo_interfaz")
  valores <- .leer_modulo_entrega4("mapeo_valores")
  generacion <- .leer_modulo_entrega4("generacion_documentos")

  expect_match(archivos, "session$onSessionEnded(function()", fixed = TRUE)
  expect_match(archivos, "guardar_archivo_subido <- function(", fixed = TRUE)
  expect_match(archivos, "registrar_temporal(destino)", fixed = TRUE)
  expect_match(interfaz, "interfaz_mapeo <- reactive({", fixed = TRUE)
  expect_match(interfaz, "output$mapeo <- renderUI({", fixed = TRUE)
  expect_match(interfaz, "output$studio_mapeo <- renderUI({", fixed = TRUE)
  expect_match(valores, "image_options_campos <- reactive({", fixed = TRUE)
  expect_match(valores, "mapeo <- reactive({", fixed = TRUE)
  expect_match(generacion, "observeEvent(input$generar, {", fixed = TRUE)
  expect_match(generacion, "generar_lote(datos, rv$plantilla, directorio_salida,",
    fixed = TRUE)
  expect_match(generacion, "output$dl_zip <- downloadHandler(", fixed = TRUE)
  expect_match(generacion, "rv$resultado <- resultado_lote", fixed = TRUE)
})
