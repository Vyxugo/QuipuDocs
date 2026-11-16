# Fase 6, Entrega 7: formatos por modo y rasterización del certificado en DPI.

.f67_archivo <- function(...) {
  f <- system.file("app", ..., package = "quipu")
  stopifnot(nzchar(f), file.exists(f))
  paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("Word y Certificate tienen elecciones independientes y DPI solo en Certificate", {
  ui <- .f67_archivo("ui.R")
  config <- .f67_archivo("modulos", "servidor", "opciones_qr_word.R")
  gen <- .f67_archivo("modulos", "servidor", "generacion_documentos.R")
  uno <- .f67_archivo("modulos", "servidor", "descargas_individuales.R")
  expect_match(ui, 'numericInput("certificado_dpi", "Resolution (DPI)", value = 300', fixed = TRUE)
  expect_match(ui, 'conditionalPanel("input.tipo == \'imagen\'"', fixed = TRUE)
  expect_match(ui, 'uiOutput("qp_export_mode_info")', fixed = TRUE)
  expect_match(config, 'c("docx", "pdf")', fixed = TRUE)
  expect_match(config, 'c("png", "jpg", "pdf")', fixed = TRUE)
  expect_match(config, 'plantilla_coincide_exportacion <- reactive', fixed = TRUE)
  expect_match(config, 'input$tipo %||% rv$tipo', fixed = TRUE)
  expect_match(gen, 'if (!plantilla_coincide_exportacion())', fixed = TRUE)
  expect_match(gen, 'formatos = formatos_elegidos', fixed = TRUE)
  expect_match(gen, 'motor_pdf = "dxpdf"', fixed = TRUE)
  expect_match(gen, 'dpi = dpi_elegido', fixed = TRUE)
  expect_match(uno, 'dpi = dpi_elegido', fixed = TRUE)
  expect_match(uno, 'motor_pdf = "dxpdf"', fixed = TRUE)
})

test_that("DPI se valida y conserva las proporciones del fondo", {
  fondo <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(400, 200, "white"), fondo)
  on.exit(unlink(fondo), add = TRUE)
  expect_identical(quipu:::.validar_dpi_certificado(300), 300L)
  for (invalido in list(71, 1201, 300.5, 0, NA_real_, Inf, "300", c(300, 400)))
    expect_error(quipu:::.validar_dpi_certificado(invalido), "DPI")
  d72 <- quipu:::.dimensiones_certificado_dpi(fondo, 72)
  d300 <- quipu:::.dimensiones_certificado_dpi(fondo, 300)
  expect_equal(as.numeric(d72[["width"]]) / d72[["height"]], 2, tolerance = 0.01)
  expect_equal(as.numeric(d300[["width"]]) / d300[["height"]], 2, tolerance = 0.01)
  expect_gt(d300[["width"]], d72[["width"]])
  expect_equal(d300[["width"]], round(297 / 25.4 * 300), tolerance = 1)
})

test_that("Certificate exporta PNG, JPG y PDF de la misma plantilla", {
  fondo <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(400, 280, "white"), fondo)
  dir <- tempfile("quipu_f67_")
  on.exit(unlink(c(fondo, dir), recursive = TRUE, force = TRUE), add = TRUE)
  datos <- data.frame(nombre = "Quipu", stringsAsFactors = FALSE)
  els <- list(diseno_imagen("{{nombre}}", x = 50, y = 50, tam = 25))
  r <- generar_lote(datos, fondo, dir_salida = dir, elementos = els,
                     formatos = c("png", "jpg", "pdf"), dpi = 150)
  expect_equal(nrow(r$errores), 0L)
  expect_setequal(tolower(tools::file_ext(r$archivos)), c("png", "jpg", "pdf"))
  expect_true(all(file.exists(r$archivos)))
  png <- r$archivos[grepl("\\.png$", r$archivos)]
  jpg <- r$archivos[grepl("\\.jpg$", r$archivos)]
  dims <- quipu:::.dimensiones_certificado_dpi(fondo, 150)
  expect_equal(magick::image_info(magick::image_read(png))$width, dims[["width"]])
  expect_equal(magick::image_info(magick::image_read(jpg))$width, dims[["width"]])
  expect_error(generar_lote(datos, fondo, tempfile(), elementos = els,
    formatos = "docx", dpi = 150), "Formats allowed")
})

test_that("Word mantiene DOCX/PDF y no admite imágenes de Certificate", {
  docx <- system.file("plantillas", "oficio_invitacion.docx", package = "quipu")
  expect_true(nzchar(docx))
  datos <- data.frame(nombre = "Quipu")
  expect_error(generar_lote(datos, docx, tempfile(), formatos = "jpg"), "Formats allowed")
  expect_error(generar_lote(datos, docx, tempfile(), formatos = "png"), "Formats allowed")
})
