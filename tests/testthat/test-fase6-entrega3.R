# Regresión de DATA y los recursos gráficos de Quipu.

.leer_fase63 <- function(ruta) {
  archivo <- system.file("app", ruta, package = "quipu")
  expect_true(nzchar(archivo))
  paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("Quipu utiliza el PNG de marca proporcionado", {
  ui <- .leer_fase63("ui.R")
  expect_match(ui, 'src = "quipu.png"', fixed = TRUE)
  expect_match(ui, 'href = "quipu.png"', fixed = TRUE)
  expect_true(file.exists(system.file("app", "www", "quipu.png", package = "quipu")))
})

test_that("DATA conserva los ID y las fuentes de datos", {
  ui <- .leer_fase63("ui.R")
  for (id in c('radioButtons("origen"', 'fileInput("archivo"',
               'textInput("url"', 'uiOutput("google_login_ui")',
               'textAreaInput("pegado"', 'uiOutput("hojas_selector_ui"',
               'textInput("man_cols"', '"man_crear"', '"man_campos"',
               '"man_fila_add"', '"man_fila_del"', '"cargar"',
               'DT::DTOutput("tabla")', 'DT::DTOutput("tabla_manual")',
               'uiOutput("datos_error")', 'uiOutput("msg_datos")',
               'uiOutput("continuar_datos")')) {
    expect_match(ui, id, fixed = TRUE)
  }
  expect_match(ui, 'col_widths = c(3, 9)', fixed = TRUE)
})

test_that("el estado de carga es informativo y no cambia la importación", {
  ui <- .leer_fase63("ui.R")
  css <- .leer_fase63(file.path("www", "quipu.css"))
  js <- .leer_fase63(file.path("www", "quipu-data.js"))
  expect_match(ui, 'id = "qp_archivo_status"', fixed = TRUE)
  expect_match(ui, 'tags$script(src = "quipu-data.js")', fixed = TRUE)
  expect_match(css, '.qp-data-upload.is-uploading .shiny-file-input-progress', fixed = TRUE)
  expect_match(css, '.qp-data-upload-status[hidden]', fixed = TRUE)
  expect_match(js, "event.name !== 'archivo'", fixed = TRUE)
  expect_match(js, 'shiny:inputchanged', fixed = TRUE)
  expect_false(grepl('Shiny.setInputValue', js, fixed = TRUE))
  expect_false(grepl('fetch(', js, fixed = TRUE))
})

test_that("los SVG locales son completos y seguros para nombres de archivo", {
  ruta <- system.file("app", "www", "iconos", package = "quipu")
  expect_true(dir.exists(ruta))
  archivos <- list.files(ruta, pattern = "[.]svg$", full.names = TRUE)
  expect_equal(length(archivos), 50L)
  for (archivo in archivos) {
    svg <- paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    expect_match(svg, "<svg", fixed = TRUE)
    expect_match(svg, 'viewBox="0 0 24 24"', fixed = TRUE)
    expect_match(svg, 'stroke="currentColor"', fixed = TRUE)
  }
  ayuda <- .leer_fase63(file.path("modulos", "componentes_ui.R"))
  expect_match(ayuda, '"^[a-z0-9-]+$"', fixed = TRUE)
  expect_match(ayuda, 'iconos', fixed = TRUE)
})

test_that("el resto de la aplicación conserva los ID y usa dxpdf", {
  ui <- .leer_fase63("ui.R")
  # El contrato original de los módulos se conserva.
  expect_match(ui, 'fileInput("up_docx"', fixed = TRUE)
  expect_match(ui, 'id = "studio_canvas"', fixed = TRUE)
  expect_match(ui, 'uiOutput("vista_ui")', fixed = TRUE)
  expect_match(ui, 'src = "quipu.js"', fixed = TRUE)
  expect_match(ui, 'src = "quipu-studio.js"', fixed = TRUE)

  # Desde Fase 6, entrega 7, el motor visible de Word/PDF es dxpdf.
  expect_match(ui, 'h6("PDF conversion engine · dxpdf")', fixed = TRUE)
  expect_match(ui, 'actionButton("ch_pdf_check", "Detect dxpdf"', fixed = TRUE)
  expect_match(ui, 'actionButton("ch_pdf_test", "Test dxpdf"', fixed = TRUE)
  # Se comprueba la ausencia de opciones antiguas, no de su mención en la ayuda.
  expect_false(grepl('"Microsoft Word (local Windows)"', ui, fixed = TRUE))
  expect_false(grepl('"LibreOffice"', ui, fixed = TRUE))
})
