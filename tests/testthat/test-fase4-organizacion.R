# Comprobación de la primera entrega de la Fase 4

test_that("los módulos de dominio y la aplicación conservan su estructura", {
  modulos <- c("docx_campos.R", "docx_vista_rapida.R",
               "compatibilidad_pdf_legado.R", "pdf_dxpdf.R",
               "certificados_diseno.R", "certificados_render.R",
               "imagenes_cache.R", "imagenes_dimensiones.R",
               "imagenes_remotas.R", "datos_lectura.R", "generacion_lotes.R")
  # El árbol R/ solo está disponible al ejecutar pruebas desde el origen.
  raiz <- testthat::test_path("..", "..")
  if (dir.exists(file.path(raiz, "R"))) {
    for (nombre in modulos) {
      archivo <- file.path(raiz, "R", nombre)
      expect_true(file.exists(archivo), info = nombre)
      expect_silent(parse(archivo))
    }
  }
  expect_true(file.exists(system.file("app", "modulos", "componentes_ui.R", package = "quipu")))
  expect_true(file.exists(system.file("app", "modulos", "auxiliares_interfaz.R", package = "quipu")))
  expect_silent(parse(system.file("app", "modulos", "componentes_ui.R", package = "quipu")))
  expect_silent(parse(system.file("app", "modulos", "auxiliares_interfaz.R", package = "quipu")))
})

test_that("las funciones públicas críticas siguen disponibles", {
  funciones <- c("leer_datos", "rellenar_docx", "campos_plantilla",
                "editar_campos_docx", "docx_a_pdf", "generar_lote",
                "diseno_imagen", "renderizar_imagen", "chasqui")
  for (nombre in funciones) {
    expect_true(exists(nombre, envir = asNamespace("quipu"),
                       mode = "function", inherits = FALSE), info = nombre)
  }
})
