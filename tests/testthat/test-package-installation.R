# Quipu regression tests use the definitive API and contracts.

test_that("Shiny assets and example templates are bundled in the installed package", {
  for (name in c("global.R", "ui.R", "server.R")) .expect_app_file(name)
  expect_true(dir.exists(.quipu_example("")))
  expect_s3_class(QuipuDocs::quipu(run = FALSE), "shiny.appobj")
})
