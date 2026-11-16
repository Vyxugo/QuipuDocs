# Regression tests for the single public Chasqui app entry point.

test_that("la entrada histórica permanece exportada y Quipu es la nueva entrada", {
  exports <- getNamespaceExports("quipu")
  expect_true("chasqui" %in% exports)
  expect_true("quipu" %in% exports)
  expect_false("chasqui_app" %in% exports)
  expect_true(is.function(chasqui))
})

test_that("chasqui builds the Shiny app without starting a server", {
  before <- getOption("shiny.maxRequestSize")
  app <- chasqui(ejecutar = FALSE)
  expect_s3_class(app, "shiny.appobj")
  expect_identical(getOption("shiny.maxRequestSize"), before)
})

test_that("chasqui abre el navegador predeterminado salvo que se desactive", {
  expect_identical(formals(chasqui)$launch.browser, TRUE)
  app <- chasqui(ejecutar = FALSE, launch.browser = FALSE)
  expect_s3_class(app, "shiny.appobj")
})
