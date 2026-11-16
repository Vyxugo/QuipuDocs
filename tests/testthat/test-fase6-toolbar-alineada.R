test_that("barra de Certificate conserva acciones en la cabecera sin desplazar", {
  app <- system.file("app", package = "quipu")
  ui <- paste(readLines(file.path(app, "ui.R"), warn = FALSE), collapse = "\n")
  css <- paste(readLines(file.path(app, "www", "quipu.css"), warn = FALSE), collapse = "\n")

  # Shiny input IDs: no duplicar ni renombrar canales existentes.
  for (id in c("el_add", "el_add_image", "el_add_qr", "studio_mode",
               "dl_diseno", "studio_export_toggle")) {
    expect_true(grepl(paste0('"', id, '"'), ui, fixed = TRUE))
  }
  expect_match(ui, 'div(class = "ch-workspace-header"', fixed = TRUE)
  expect_match(ui, 'div(class = "ch-studio-toolbar"', fixed = TRUE)
  expect_match(ui, 'div(class = "qp-certificate-commandrow"', fixed = TRUE)

  # El CSS neutraliza el desplazamiento heredado, SOLO en Certificate.
  expect_match(css, 'body.ch-studio-image-active .ch-workspace-header .ch-studio-toolbar {', fixed = TRUE)
  expect_match(css, 'position: static;', fixed = TRUE)
  expect_match(css, 'top: auto;', fixed = TRUE)
})
