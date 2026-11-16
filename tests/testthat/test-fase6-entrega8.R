# Fase 6 / Entrega 8 — paridad del PDF y exportador de ZIP por plantilla.

.f68_texto <- function(...) {
  archivo <- system.file(..., package = "quipu", mustWork = TRUE)
  paste(readLines(archivo, encoding = "UTF-8", warn = FALSE), collapse = "\n")
}

test_that("PDF de lote prepara QR e imágenes solo sobre copia DOCX", {
  archivo <- testthat::test_path("..", "..", "R", "generacion_lotes.R")
  if (!file.exists(archivo)) skip("R source unavailable in installed package")
  codigo <- paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  # El archivo de salida no debe convertirse en el lugar donde se ajusta el QR.
  expect_match(codigo, 'file.copy(docx_ok[j], copia, overwrite = TRUE)', fixed = TRUE)
  expect_match(codigo, '.preparar_docx_pdf_figuras(copia)', fixed = TRUE)
  expect_match(codigo, 'docx_a_pdf(preparados, d_pdf', fixed = TRUE)
  expect_false(grepl('.preparar_docx_pdf_figuras(docx_ok', codigo, fixed = TRUE))
  a <- regexpr('rellenar_docx(plantilla, v, f', codigo, fixed = TRUE)[1]
  b <- regexpr('.preparar_docx_pdf_figuras(copia)', codigo, fixed = TRUE)[1]
  c <- regexpr('docx_a_pdf(preparados, d_pdf', codigo, fixed = TRUE)[1]
  expect_true(a > 0 && b > a && c > b)
})

test_that("Exportador compartido ofrece nombre ZIP, DPI y test optativo", {
  ui <- .f68_texto("app", "ui.R")
  server <- .f68_texto("app", "modulos", "servidor", "generacion_documentos.R")
  css <- .f68_texto("app", "www", "quipu.css")
  expect_match(ui, 'textInput("nombre_zip", "ZIP file name", value = "", placeholder = "Document name")', fixed = TRUE)
  expect_match(ui, 'checkboxInput("prueba", "Test mode: first row only", FALSE)', fixed = TRUE)
  expect_match(ui, 'numericInput("certificado_dpi", "Resolution (DPI)", value = 300', fixed = TRUE)
  expect_match(ui, 'conditionalPanel("output.qp_zip_ready"', fixed = TRUE)
  expect_match(server, 'r$nombre_zip %||% .qp_nombre_paquete', fixed = TRUE)
  expect_match(server, 'output$qp_zip_ready <- reactive', fixed = TRUE)
  expect_match(server, 'output$qp_export_result <- renderUI', fixed = TRUE)
  expect_false(grepl('tableOutput("archivos")', ui, fixed = TRUE))
  expect_false(grepl('verbatimTextOutput("log")', ui, fixed = TRUE))
  expect_match(css, 'margin-right:0 !important;', fixed = TRUE)
})

test_that("PDF de Word en lote preserva DOCX original", {
  skip_if_not_installed("qrcode")
  skip_if(!nzchar(detectar_motor_pdf("dxpdf")))
  plantilla <- testthat::test_path("fixtures", "oficio_qr_forma_word.docx")
  destino <- tempfile("quipu_f68_")
  on.exit(unlink(c(destino, paste0(destino, ".zip")),
                 recursive = TRUE, force = TRUE), add = TRUE)
  datos <- data.frame(qr_enlace = "https://example.org/quipu/f68")
  res <- generar_lote(datos, plantilla, destino,
    formatos = c("docx", "pdf"), comprimir = TRUE,
    render_as = c(qr_enlace = "qr"), motor_pdf = "dxpdf")
  expect_equal(nrow(res$errores), 0L)
  expect_true(file.exists(res$zip))
  expect_setequal(tolower(tools::file_ext(res$archivos)), c("pdf", "docx"))
  docx <- res$archivos[grepl("[.]docx$", res$archivos)]
  descompreso <- tempfile("quipu_f68_docx_")
  dir.create(descompreso)
  on.exit(unlink(descompreso, recursive = TRUE), add = TRUE)
  zip::unzip(docx, exdir = descompreso)
  texto <- paste(readLines(file.path(descompreso, "word", "document.xml"),
                            warn = FALSE), collapse = "")
  # El DOCX final mantiene el relleno de figura Word, sin cambio destructivo.
  expect_match(texto, 'rIdChQR', fixed = TRUE)
  expect_match(texto, 'wps:wsp', fixed = TRUE)
})
