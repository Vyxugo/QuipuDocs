
# Validación de QR e imagen con dxpdf. Ejecutar desde la raíz de Quipu.

# 1. Cargar Quipu desde el proyecto local.
if (!requireNamespace("pkgload", quietly = TRUE))
  stop("Instala pkgload para ejecutar esta validación: install.packages('pkgload')")
pkgload::load_all(".", quiet = TRUE)

# 2. Definir los archivos
raiz <- system.file("plantillas", package = "quipu")
if (!nzchar(raiz)) stop("No se encontraron las plantillas Quipu.")
# La plantilla incluida contiene QR; puede indicarse una plantilla adicional
# con el campo {{imagen}} mediante QUIPU_TEST_DOCX para probar ambos recursos.
plantilla <- Sys.getenv("QUIPU_TEST_DOCX", file.path(raiz, "oficio_invitacion.docx"))
excel <- file.path(raiz, "datos_ejemplo.xlsx")
if (!file.exists(plantilla) || !file.exists(excel))
  stop("Plantilla DOCX o libro XLSX no disponible.")
if (!"imagen" %in% campos_plantilla(plantilla))
  message("La plantilla de ejemplo no contiene {{imagen}}: valida QR, no imagen.")

# 3. Leer los datos de Excel
datos <- leer_datos(excel, hoja = "oficios")

# 4. Seleccionar la primera fila
fila <- datos[1, , drop = FALSE]

# Relacionar el enlace de Excel con el campo QR
fila$qr_enlace <- fila$enlace

# 5. Definir los tipos de campos
tipos <- c(
  qr_enlace = "qr",
  imagen = "image"
)

# 6. Crear una carpeta de resultados
salida <- file.path(tempdir(), "prueba_qr_imagen_dxpdf")
dir.create(salida, recursive = TRUE, showWarnings = FALSE)

# 7. Generar DOCX y PDF
inicio <- proc.time()[["elapsed"]]

resultado <- generar_lote(
  datos = fila,
  plantilla = plantilla,
  dir_salida = salida,
  formatos = c("docx", "pdf"),
  render_as = tipos,
  motor_pdf = "dxpdf",
  comprimir = FALSE
)

tiempo <- proc.time()[["elapsed"]] - inicio

# 8. Mostrar los resultados
cat("\nTiempo total:", round(tiempo, 3), "segundos\n")
print(resultado$archivos)
print(resultado$errores)
print(resultado$avisos)

# 9. Abrir el PDF generado
pdfs <- resultado$archivos[
  grepl("\\.pdf$", resultado$archivos, ignore.case = TRUE)
]

if (length(pdfs)) {
  if (.Platform$OS.type == "windows") shell.exec(pdfs[[1]])
  else utils::browseURL(pdfs[[1]])
}

# 10. Mostrar una tabla resumen
tabla <- data.frame(
  fila = 1,
  motor = "dxpdf",
  tiempo_segundos = round(tiempo, 3),
  archivos_generados = length(resultado$archivos),
  errores = nrow(resultado$errores),
  pdf_generado = length(pdfs) > 0
)

print(tabla)

if (interactive()) View(tabla)
