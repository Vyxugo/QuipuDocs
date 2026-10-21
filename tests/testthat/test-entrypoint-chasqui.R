# Regression tests for the single public Chasqui app entry point.

test_that("chasqui is the only exported Shiny app launcher", {
  exports <- getNamespaceExports("chasqui")
  expect_true("chasqui" %in% exports)
  expect_false("chasqui_app" %in% exports)
  expect_true(is.function(chasqui))
})

test_that("chasqui builds the Shiny app without starting a server", {
  before <- getOption("shiny.maxRequestSize")
  app <- chasqui(ejecutar = FALSE)
  expect_s3_class(app, "shiny.appobj")
  expect_identical(getOption("shiny.maxRequestSize"), before)
})
