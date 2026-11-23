# Quipu regression tests use the definitive API and contracts.

test_that("The installed Shiny app resolves all server modules in English directories", {
  modules <- list.files(.quipu_app_file("modules", "server"), pattern = "\\.R$")
  expect_gte(length(modules), 23L)
  expect_true(all(c("certificate_objects.R", "data_import.R", "pdf_preview.R") %in% modules))
  expect_false(dir.exists(file.path(.quipu_app_file(), "modulos")))
})
