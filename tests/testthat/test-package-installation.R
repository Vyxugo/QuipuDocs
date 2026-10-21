# Phase 1 regression tests: packaging and starting the app.

test_that("the installed package contains a complete Shiny application", {
  dir <- system.file("app", package = "chasqui")
  expect_true(nzchar(dir))

  needed <- c("global.R", "ui.R", "server.R",
              "www/chasqui.css", "www/chasqui.js", "www/chakana.svg")
  for (file in needed) {
    expect_true(file.exists(file.path(dir, file)), info = file)
  }
})

test_that("all four example files are packaged", {
  dir <- chasqui_ejemplos()
  expect_true(nzchar(dir))

  needed <- c("datos_ejemplo.xlsx", "oficio_invitacion.docx",
              "certificado_fondo.png", "certificado_diseno.json")
  for (file in needed) {
    expect_true(file.exists(file.path(dir, file)), info = file)
  }
})

test_that("app object can be constructed without a server or global side effects", {
  old <- getOption("shiny.maxRequestSize")
  app <- chasqui(ejecutar = FALSE)
  expect_s3_class(app, "shiny.appobj")
  expect_identical(getOption("shiny.maxRequestSize"), old)
})

test_that("resources can be found from another working directory", {
  wd <- getwd()
  on.exit(setwd(wd), add = TRUE)
  setwd(tempdir())
  expect_true(nzchar(system.file("app", "server.R", package = "chasqui")))
  expect_true(file.exists(file.path(chasqui_ejemplos(), "oficio_invitacion.docx")))
})
