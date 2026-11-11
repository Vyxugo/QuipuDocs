# Phase 8.2.1: compact workspace, fit-based zoom and justifying text.

test_that("justified alignment is valid, saved, and restored without changing old defaults", {
  original <- diseno_imagen("El cacao es un cultivo con importancia regional", ancho = 60)
  expect_identical(original$alineacion, "centro")
  justified <- diseno_imagen("El cacao es un cultivo con importancia regional",
                            ancho = 60, alineacion = "justificado")
  expect_identical(justified$alineacion, "justificado")
  expect_equal(chasqui:::.studio_formato_seguro(original, "alineacion", "justificado"),
               list(alineacion = "justificado"))
  expect_null(chasqui:::.studio_formato_seguro(original, "alineacion", "unknown"))
  path <- tempfile(fileext = ".json")
  guardar_diseno(list(original, justified), path)
  restored <- leer_diseno(path)
  expect_identical(vapply(restored, `[[`, character(1), "alineacion"),
                   c("centro", "justificado"))
})

test_that("magick exports justified text and leaves existing alignment available", {
  path <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(640, 400, color = "white"), path)
  lines <- "Un certificado personalizado facilita verificar datos de muchas personas."
  out <- renderizar_imagen(path, list(diseno_imagen(lines, x = 50, y = 50,
    tam = 28, ancho = 44, alineacion = "justificado")))
  expect_s3_class(out, "magick-image")
  expect_equal(magick::image_info(out)$width, 640)
  left <- renderizar_imagen(path, list(diseno_imagen(lines, alineacion = "izquierda")))
  expect_s3_class(left, "magick-image")
})

test_that("certificate editor mode and existing Shiny IDs are preserved", {
  ui <- paste(readLines(system.file("app", "ui.R", package = "chasqui"),
                        warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  js <- paste(readLines(system.file("app", "www", "chasqui-studio.js", package = "chasqui"),
                        warn = FALSE), collapse = "\n")
  server <- paste(readLines(system.file("app", "server.R", package = "chasqui"),
                            warn = FALSE), collapse = "\n")
  expect_match(ui, 'class = "ch-workspace-header"', fixed = TRUE)
  expect_match(ui, 'radioButtons("tipo", NULL', fixed = TRUE)
  expect_match(ui, '`data-studio-tab` = "data"', fixed = TRUE)
  expect_match(ui, 'id = "studio_font_justify"', fixed = TRUE)
  expect_match(ui, 'id = "studio_zoom_100"', fixed = TRUE)
  expect_match(js, "let activeTab = 'data'", fixed = TRUE)
  expect_match(js, "initZoomGestures()", fixed = TRUE)
  expect_match(js, "kind: 'deselect'", fixed = TRUE)
  expect_match(server, 'identical(a$kind, "deselect")', fixed = TRUE)
  # The separate Word flow and the existing export inputs still exist.
  expect_match(ui, 'input.tipo == \'word\'', fixed = TRUE)
  expect_match(ui, 'checkboxGroupInput("formatos"', fixed = TRUE)
})
