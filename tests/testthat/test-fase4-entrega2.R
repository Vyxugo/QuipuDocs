# Modularización del servidor sin cambiar los contratos públicos.

.modulos_servidor_esperados <- c(
  "auxiliares_sesion", "datos_manuales", "plantillas_entrada",
  "plantillas_campos", "configuracion_documentos", "descargas_individuales"
)

test_that("los módulos del servidor están incluidos y son válidos", {
  for (nombre in .modulos_servidor_esperados) {
    archivo <- system.file("app", "modulos", "servidor",
      paste0(nombre, ".R"), package = "quipu", mustWork = TRUE)
    expect_true(file.exists(archivo), info = nombre)
    expect_silent(parse(archivo))
  }
})

test_that("la sesión carga cada módulo una sola vez y respeta el orden", {
  archivo <- system.file("app", "server.R", package = "quipu", mustWork = TRUE)
  expect_silent(parse(archivo))
  texto <- paste(readLines(archivo, warn = FALSE), collapse = "\n")
  posiciones <- vapply(.modulos_servidor_esperados, function(nombre) {
    llamada <- paste0('cargar_modulo_servidor("', nombre, '")')
    coincidencia <- gregexpr(llamada, texto, fixed = TRUE)[[1L]]
    expect_length(coincidencia, 1L)
    expect_gt(coincidencia[[1L]], 0L)
    coincidencia[[1L]]
  }, integer(1L))
  expect_true(all(diff(posiciones) > 0L))
  expect_match(texto, "sys.source(archivo, envir = parent.frame())", fixed = TRUE)
})

test_that("los nombres internos son descriptivos y no cambian las interfaces", {
  dir_modulos <- system.file("app", "modulos", "servidor", package = "quipu",
    mustWork = TRUE)
  textos <- paste(vapply(list.files(dir_modulos, pattern = "\\.R$", full.names = TRUE),
    function(archivo) paste(readLines(archivo, warn = FALSE), collapse = "\n"),
    character(1)), collapse = "\n")
  for (nombre in c("crear_tabla_manual", "actualizar_tabla_manual",
                   "editar_plantilla_actual", "normalizar_nombre_descarga",
                   "formato_descarga_individual")) {
    expect_match(textos, paste0(nombre, " <- function"), fixed = TRUE)
  }
  for (nombre in c("tabla_vacia <- function", "nueva_manual <- function",
                   "limpiar_nombre <- function", "formato_uno <- function"))
    expect_false(grepl(nombre, textos, fixed = TRUE))
  archivo <- system.file("app", "server.R", package = "quipu", mustWork = TRUE)
  servidor <- paste(readLines(archivo, warn = FALSE), collapse = "\n")
  archivo_datos <- system.file("app", "modulos", "servidor", "datos_importacion.R",
    package = "quipu", mustWork = TRUE)
  datos_importacion <- paste(readLines(archivo_datos, warn = FALSE), collapse = "\n")
  archivo_previsualizacion <- system.file("app", "modulos", "servidor",
    "previsualizacion_certificados.R", package = "quipu", mustWork = TRUE)
  previsualizacion_certificados <- paste(readLines(archivo_previsualizacion,
    warn = FALSE), collapse = "\n")
  expect_match(servidor, 'cargar_modulo_servidor("datos_importacion")', fixed = TRUE)
  expect_match(datos_importacion, 'observeEvent(input$cargar, {', fixed = TRUE)
  expect_match(servidor, 'session$registerDataObj(', fixed = TRUE)
  expect_match(servidor, 'cargar_modulo_servidor("previsualizacion_certificados")', fixed = TRUE)
  expect_match(previsualizacion_certificados, 'studio_snapshot <- debounce', fixed = TRUE)
})

test_that("los nuevos módulos no tienen separadores decorativos", {
  for (nombre in .modulos_servidor_esperados) {
    archivo <- system.file("app", "modulos", "servidor",
      paste0(nombre, ".R"), package = "quipu", mustWork = TRUE)
    lineas <- readLines(archivo, warn = FALSE)
    expect_false(any(grepl("^[[:space:]]*#[[:space:]]*[-=]{5,}", lineas)), info = nombre)
  }
})
