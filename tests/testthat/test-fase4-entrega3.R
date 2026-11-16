# Validación estructural de la tercera entrega de Quipu

.modulos_entrega3 <- c(
  "campos_renderizado", "certificados_objetos", "previsualizacion_valores",
  "opciones_qr_word", "resumen_generacion"
)

test_that("los nuevos módulos tienen sintaxis R válida y comentarios sencillos", {
  for (nombre in .modulos_entrega3) {
    archivo <- system.file("app", "modulos", "servidor",
      paste0(nombre, ".R"), package = "quipu", mustWork = TRUE)
    expect_true(file.exists(archivo))
    expect_silent(parse(archivo))
    lineas <- readLines(archivo, warn = FALSE, encoding = "UTF-8")
    expect_false(any(grepl("^[[:space:]]*#[[:space:]]*[-=]{5,}", lineas)))
  }
})

test_that("los módulos se inicializan una vez y en su orden de dependencia", {
  archivo <- system.file("app", "server.R", package = "quipu", mustWork = TRUE)
  expect_silent(parse(archivo))
  servidor <- paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"),
    collapse = "\n")
  posiciones <- vapply(.modulos_entrega3, function(nombre) {
    llamada <- paste0('cargar_modulo_servidor("', nombre, '")')
    coincidencias <- gregexpr(llamada, servidor, fixed = TRUE)[[1L]]
    expect_length(coincidencias, 1L)
    expect_gt(coincidencias[[1L]], 0L)
    coincidencias[[1L]]
  }, integer(1L))
  expect_true(all(diff(posiciones) > 0L))
})

test_that("se mantienen los contratos principales de Shiny", {
  directorio <- system.file("app", "modulos", "servidor", package = "quipu",
    mustWork = TRUE)
  leer_modulo <- function(nombre) paste(readLines(
    file.path(directorio, paste0(nombre, ".R")), warn = FALSE,
    encoding = "UTF-8"), collapse = "\n")
  expect_match(leer_modulo("campos_renderizado"),
    'render_as_campos <- reactive({', fixed = TRUE)
  expect_match(leer_modulo("certificados_objetos"),
    'output$dl_diseno <- downloadHandler(', fixed = TRUE)
  expect_match(leer_modulo("previsualizacion_valores"),
    'valores_vista <- reactive(valores_base())', fixed = TRUE)
  expect_match(leer_modulo("opciones_qr_word"),
    'output$word_qr_options <- renderUI({', fixed = TRUE)
  expect_match(leer_modulo("resumen_generacion"),
    'output$resumen_gen <- renderUI({', fixed = TRUE)
})
