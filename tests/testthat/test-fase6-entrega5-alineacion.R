test_that("DATA respeta los anchos nativos de DataTables con scrollX", {
  app <- system.file("app", package = "quipu")
  css <- paste(readLines(file.path(app, "www", "quipu.css"), warn = FALSE), collapse = "\n")
  js <- paste(readLines(file.path(app, "www", "quipu-data.js"), warn = FALSE), collapse = "\n")
  data <- paste(readLines(file.path(app, "modulos", "servidor", "datos_vista.R"), warn = FALSE), collapse = "\n")
  manual <- paste(readLines(file.path(app, "modulos", "servidor", "datos_manuales.R"), warn = FALSE), collapse = "\n")

  expect_false(grepl(".ch-data-table-area table.dataTable { width:100% !important", css, fixed = TRUE))
  expect_match(css, ".ch-data-table-area table.dataTable { width:100%;", fixed = TRUE)
  expect_match(js, "syncVisibleTables", fixed = TRUE)
  expect_match(js, "$(this).DataTable().columns.adjust();", fixed = TRUE)
  expect_match(js, "init.dt", fixed = TRUE)
  expect_match(js, "input[name=", fixed = TRUE)
  expect_match(data, "scrollX = TRUE", fixed = TRUE)
  expect_match(manual, "scrollX = TRUE", fixed = TRUE)
})

test_that("Certificate inicia Data/Objects/Properties sin espacio superior", {
  app <- system.file("app", package = "quipu")
  css <- paste(readLines(file.path(app, "www", "quipu.css"), warn = FALSE), collapse = "\n")
  ui <- paste(readLines(file.path(app, "ui.R"), warn = FALSE), collapse = "\n")
  expect_match(css, "body.ch-studio-image-active .ch-studio-grid > .ch-studio-sidebar {", fixed = TRUE)
  expect_match(css, "top: 0;", fixed = TRUE)
  expect_match(ui, 'div(class = "ch-studio-sidebar-tabs"', fixed = TRUE)
  expect_match(ui, 'div(class = "qp-certificate-commandrow"', fixed = TRUE)
  for (id in c("el_add", "el_add_image", "el_add_qr", "studio_mode", "dl_diseno",
               "studio_export_toggle", "tabla", "tabla_manual")) {
    expect_match(ui, paste0('"', id, '"'), fixed = TRUE)
  }
})
