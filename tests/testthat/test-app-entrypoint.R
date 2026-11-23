# Quipu regression tests use the definitive API and contracts.

test_that("The public Quipu launcher returns a Shiny application without starting a server", {
  skip_if_not_installed("shiny")
  app <- quipu::quipu(run = FALSE)
  expect_s3_class(app, "shiny.appobj")
  expect_error(quipu::quipu(run = NA))
})
