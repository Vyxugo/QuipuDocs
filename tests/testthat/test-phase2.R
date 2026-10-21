# Regression tests for phase 2: data ingestion, numbering and ZIP results.
# They use only local test fixtures, never Google authentication.

ejemplo_p2 <- function(archivo) {
  system.file("plantillas", archivo, package = "chasqui", mustWork = TRUE)
}

test_that("un Excel subido desde Shiny se lee aunque su ruta no tenga extensión", {
  temporal <- tempfile("subida_shiny_")
  expect_true(file.copy(ejemplo_p2("datos_ejemplo.xlsx"), temporal))
  on.exit(unlink(temporal), add = TRUE)

  datos <- leer_datos(temporal, hoja = "oficios",
                      nombre_archivo = "datos_ejemplo.xlsx")
  expect_equal(nrow(datos), 3L)
  expect_equal(datos$numero[1], "0190")
})

test_that("CSV temporal sin extensión utiliza el nombre original", {
  temporal <- tempfile("subida_csv_")
  writeLines(c("codigo,nombre", "001,Ana", "002,Luis"), temporal)
  on.exit(unlink(temporal), add = TRUE)

  datos <- leer_datos(temporal, nombre_archivo = "destinatarios.csv")
  expect_equal(datos$codigo, c("001", "002"))
})

test_that("no se descartan columnas que colisionan al normalizar", {
  datos <- data.frame("Institución" = "A", Institucion = "B",
                      check.names = FALSE)
  expect_error(validar_datos(datos, "institucion"), "repiten")
  expect_error(valores_fila(datos, 1), "repiten")
  expect_error(mapear_datos(datos, "institucion", list()), "repiten")
  texto <- paste0("Institución\tInstitucion\nA\tB")
  expect_error(datos_desde_texto(texto), "repiten")
})

test_that("un documento individual conserva su número original", {
  valores <- list(nombre = "Ana", numero = "0190")
  r <- generar_uno(ejemplo_p2("oficio_invitacion.docx"), valores,
                   formatos = "docx", indices = 5L,
                   patron_nombre = "oficio_{{n}}")
  on.exit(unlink(r$dir, recursive = TRUE), add = TRUE)
  expect_equal(nrow(r$errores), 0L)
  expect_equal(basename(r$archivos), "oficio_5.docx")
})

test_that("ZIP contiene solo archivos de la generación actual", {
  dir <- tempfile("salida_phase2_")
  dir.create(file.path(dir, "Word"), recursive = TRUE)
  writeLines("anterior", file.path(dir, "Word", "viejo.docx"))
  on.exit(unlink(c(dir, paste0(dir, ".zip")), recursive = TRUE), add = TRUE)

  datos <- data.frame(nombre = "Ana", numero = "0001")
  r <- generar_lote(datos, ejemplo_p2("oficio_invitacion.docx"),
                    dir_salida = dir, formatos = "docx",
                    patron_nombre = "nuevo_{{n}}", comprimir = TRUE)
  expect_equal(nrow(r$errores), 0L)
  expect_true(file.exists(r$zip))
  contenido <- utils::unzip(r$zip, list = TRUE)$Name
  expect_true(any(grepl("nuevo_1.docx", contenido, fixed = TRUE)))
  expect_false(any(grepl("viejo.docx", contenido, fixed = TRUE)))
})

test_that("se generan DOCX por defecto sin requerir LibreOffice", {
  datos <- data.frame(nombre = "Ana")
  r <- generar_lote(datos, ejemplo_p2("oficio_invitacion.docx"),
                    dir_salida = tempfile("docx_default_"))
  on.exit(unlink(r$dir, recursive = TRUE), add = TRUE)
  expect_equal(nrow(r$errores), 0L)
  expect_equal(tools::file_ext(r$archivos), "docx")
})
