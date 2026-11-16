# Migración del paquete R a Quipu sin alterar los contratos de Shiny.

test_that("el paquete se llama quipu y conserva las funciones públicas", {
  expect_identical(unname(getNamespaceName(asNamespace("quipu"))), "quipu")
  exports <- getNamespaceExports("quipu")
  expect_true(all(c("quipu", "chasqui", "leer_datos", "rellenar_docx",
    "generar_lote", "chasqui_ejemplos") %in% exports))
})

test_that("ambos nombres abren la misma aplicación sin lanzarla", {
  previous <- getOption("shiny.maxRequestSize")
  expect_identical(formals(quipu)$launch.browser, TRUE)
  expect_identical(formals(chasqui)$launch.browser, TRUE)
  expect_s3_class(quipu(ejecutar = FALSE), "shiny.appobj")
  expect_s3_class(chasqui(ejecutar = FALSE), "shiny.appobj")
  expect_identical(getOption("shiny.maxRequestSize"), previous)
})

test_that("Shiny busca sus archivos en el paquete quipu", {
  app <- system.file("app", package = "quipu")
  expect_true(nzchar(app))
  for (path in c("global.R", "ui.R", "server.R",
    "www/quipu.css", "www/quipu.js")) {
    expect_true(file.exists(file.path(app, path)), info = path)
  }
  for (name in c("global.R", "ui.R", "server.R", "google-auth.R")) {
    content <- paste(readLines(file.path(app, name), warn = FALSE,
      encoding = "UTF-8"), collapse = "\n")
    expect_false(grepl('package = "chasqui"', content, fixed = TRUE))
    expect_false(grepl('library(chasqui)', content, fixed = TRUE))
    expect_false(grepl('chasqui:::', content, fixed = TRUE))
  }
})

test_that("la configuración PDF anterior se retira, Google conserva OAuth y la UI usa Quipu", {
  app <- system.file("app", package = "quipu")
  global <- paste(readLines(file.path(app, "global.R"), warn = FALSE), collapse = "\n")
  google <- paste(readLines(file.path(app, "google-auth.R"), warn = FALSE), collapse = "\n")
  ui <- paste(readLines(file.path(app, "ui.R"), warn = FALSE), collapse = "\n")
  expect_false(grepl('tools::R_user_dir("chasqui", which = "config")', global, fixed = TRUE))
  expect_match(global, "dxpdf", fixed = TRUE)
  expect_match(google, 'tools::R_user_dir("chasqui", which = "data")', fixed = TRUE)
  expect_match(ui, '"quipu.css"', fixed = TRUE)
  expect_match(ui, '"quipu.js"', fixed = TRUE)
})
