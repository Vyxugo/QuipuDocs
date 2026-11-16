# Ejecutar desde la raíz del proyecto en RStudio con dependencias instaladas.
# Estas comprobaciones NO modifican documentos del usuario ni despliegan la app.
if (!requireNamespace("pkgload", quietly = TRUE)) {
  stop("Instale pkgload para ejecutar la validación.", call. = FALSE)
}
if (!requireNamespace("testthat", quietly = TRUE)) {
  stop("Instale testthat para ejecutar la validación.", call. = FALSE)
}
if (!file.exists("DESCRIPTION") || !dir.exists("inst/app")) {
  stop("Ejecute este archivo desde la carpeta raíz quipu/.", call. = FALSE)
}
pkgload::load_all(".")
cat("Motor DOCX -> PDF: ", detectar_motor_pdf("dxpdf"), "\n", sep = "")
cat("Comprobando todos los testthat del proyecto...\n")
testthat::test_local(".")
cat("Comprobando que la aplicación puede construirse...\n")
app <- quipu(ejecutar = FALSE)
stopifnot(inherits(app, "shiny.appobj"))
cat("Validación automatizada solicitada terminada.\n")
cat("AÚN FALTA: revisar manualmente Word/Certificate/ZIP con imágenes/QR en Windows.\n")
