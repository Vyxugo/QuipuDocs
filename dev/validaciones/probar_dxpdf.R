
# ============================================================
# QUIPU - PRUEBA DE CONVERSION DOCX A PDF CON DXPDF
# Prueba independiente: no modifica archivos del paquete Quipu
# ============================================================

# CONFIGURACION
n_pruebas <- 5L
limite_ms <- 3000
timeout_segundos <- 10L

# 1. SELECCIONAR DOCUMENTO WORD
# Ejecutar desde la raíz del proyecto con pkgload::load_all(".").
# También funciona tras instalar el paquete quipu.
docx <- system.file("plantillas", "oficio_invitacion.docx", package = "quipu")
if (!nzchar(docx) || !file.exists(docx))
  stop("No se encontró oficio_invitacion.docx; instala/carga Quipu primero.")
docx <- normalizePath(docx, winslash = "/", mustWork = TRUE)

cat("Documento:", basename(docx), "\n")
cat("Existe:", file.exists(docx), "\n")
cat("Tamaño:", file.info(docx)$size, "bytes\n")

# 2. COMPROBAR PYTHON
python <- unname(Sys.which("py"))

if (!nzchar(python)) {
  stop(
    "No se encontro Python Launcher.\n",
    "Instala Python y comprueba: py -3 --version"
  )
}

# 3. PREPARAR CARPETA DE RESULTADOS
carpeta <- file.path(
  tempdir(),
  paste0("quipu_prueba_dxpdf_", format(Sys.time(), "%Y%m%d_%H%M%S"))
)

dir.create(carpeta, recursive = TRUE, showWarnings = FALSE)

if (!dir.exists(carpeta)) {
  stop("No se pudo crear la carpeta de resultados.")
}

carpeta <- normalizePath(carpeta, winslash = "/")

# 4. CREAR PUENTE TEMPORAL R -> PYTHON -> DXPDF
script_python <- file.path(carpeta, "convertir.py")

writeLines(c(
  "import sys",
  "import dxpdf",
  "if len(sys.argv) == 3:",
  "    dxpdf.convert_file(sys.argv[1], sys.argv[2])",
  "else:",
  "    print('dxpdf disponible')"
), script_python)

ejecutar_python <- function(argumentos, log) {
  tryCatch(
    suppressWarnings(
      system2(
        python,
        args = c("-3", shQuote(argumentos)),
        stdout = log,
        stderr = log,
        wait = TRUE,
        timeout = timeout_segundos
      )
    ),
    error = function(e) {
      writeLines(conditionMessage(e), log)
      999L
    }
  )
}

# 5. COMPROBAR QUE DXPDF ESTA INSTALADO
log_inicial <- file.path(carpeta, "comprobacion.txt")

estado <- ejecutar_python(script_python, log_inicial)

if (!identical(as.integer(estado), 0L)) {
  stop(
    "Python no puede cargar dxpdf.\n",
    paste(readLines(log_inicial, warn = FALSE), collapse = "\n"),
    "\nInstalalo con: py -3 -m pip install dxpdf==0.8.1"
  )
}

cat("\nMotor dxpdf detectado correctamente.\n")
cat("Documento:", basename(docx), "\n")
cat("Repeticiones:", n_pruebas, "\n\n")

# 6. FUNCION PARA MEDIR TIEMPO EN MILISEGUNDOS
reloj <- function() unname(proc.time()[["elapsed"]]) * 1000

resultados <- vector("list", n_pruebas)
pdf_final <- NULL

# 7. REALIZAR LAS CONVERSIONES
for (i in seq_len(n_pruebas)) {
  
  cat("Ejecutando prueba", i, "de", n_pruebas, "...\n")
  
  entrada <- file.path(carpeta, sprintf("entrada_%02d.docx", i))
  pdf <- file.path(carpeta, sprintf("resultado_%02d.pdf", i))
  log <- file.path(carpeta, sprintf("conversion_%02d.log", i))
  
  inicio_total <- reloj()
  
  # Preparar una copia nueva del DOCX
  inicio <- reloj()
  copiado <- file.copy(docx, entrada, overwrite = FALSE)
  tiempo_preparacion <- reloj() - inicio
  
  if (!copiado) stop("No se pudo copiar el DOCX.")
  
  # Convertir DOCX -> PDF
  inicio <- reloj()
  estado <- ejecutar_python(
    c(script_python, entrada, pdf),
    log
  )
  tiempo_conversion <- reloj() - inicio
  
  # Verificar que el PDF sea valido
  inicio <- reloj()
  
  existe <- file.exists(pdf)
  tamano <- if (existe) file.info(pdf)$size else 0
  
  pdf_valido <- isTRUE(
    existe && !is.na(tamano) && tamano > 5 &&
      identical(
        readChar(pdf, nchars = 5L, useBytes = TRUE),
        "%PDF-"
      )
  )
  
  correcto <- identical(as.integer(estado), 0L) && pdf_valido
  
  # Contar paginas si pdftools ya esta instalado
  paginas <- NA_integer_
  
  if (correcto && requireNamespace("pdftools", quietly = TRUE)) {
    paginas <- tryCatch(
      pdftools::pdf_info(pdf)$pages,
      error = function(e) NA_integer_
    )
  }
  
  tiempo_verificacion <- reloj() - inicio
  tiempo_total <- reloj() - inicio_total
  
  resultados[[i]] <- data.frame(
    prueba = i,
    preparacion_ms = round(tiempo_preparacion, 2),
    conversion_ms = round(tiempo_conversion, 2),
    verificacion_ms = round(tiempo_verificacion, 2),
    total_ms = round(tiempo_total, 2),
    pdf_kb = round(tamano / 1024, 2),
    paginas = paginas,
    cumple_3s = correcto && tiempo_total <= limite_ms,
    estado = if (correcto) "OK" else "ERROR"
  )
  
  if (correcto) {
    pdf_final <- pdf
    cat(sprintf("  OK - %.2f ms\n", tiempo_total))
  } else {
    cat("  ERROR DE CONVERSION\n")
    cat(paste(readLines(log, warn = FALSE), collapse = "\n"), "\n")
    break
  }
}

# 8. TABLA DE RESULTADOS
tabla <- do.call(
  rbind,
  Filter(Negate(is.null), resultados)
)

cat("\n========== RESULTADOS DXPDF ==========\n")
print(tabla, row.names = FALSE)

# 9. TABLA RESUMEN
tiempos_ok <- tabla$total_ms[tabla$estado == "OK"]

resumen <- data.frame(
  indicador = c(
    "Pruebas ejecutadas",
    "Conversiones correctas",
    "Primera conversion (ms)",
    "Promedio total (ms)",
    "Mediana total (ms)",
    "Percentil 95 (ms)",
    "Cumplen menos de 3 segundos"
  ),
  valor = c(
    nrow(tabla),
    length(tiempos_ok),
    round(tabla$total_ms[1], 2),
    if (length(tiempos_ok)) round(mean(tiempos_ok), 2) else NA,
    if (length(tiempos_ok)) round(median(tiempos_ok), 2) else NA,
    if (length(tiempos_ok)) {
      round(unname(quantile(tiempos_ok, 0.95)), 2)
    } else NA,
    sum(tabla$cumple_3s)
  )
)

cat("\n========== RESUMEN ==========\n")
print(resumen, row.names = FALSE)

# 10. GUARDAR TABLAS EN CSV
archivo_tabla <- file.path(carpeta, "resultados_dxpdf.csv")
archivo_resumen <- file.path(carpeta, "resumen_dxpdf.csv")

write.csv(tabla, archivo_tabla, row.names = FALSE)
write.csv(resumen, archivo_resumen, row.names = FALSE)

cat("\nResultados guardados en:\n", carpeta, "\n")

# 11. MOSTRAR EL PDF EN WINDOWS
if (!is.null(pdf_final) && file.exists(pdf_final)) {
  cat("\nAbriendo PDF generado...\n")
  
  inicio <- reloj()
  
  if (.Platform$OS.type == "windows") {
    shell.exec(pdf_final)
  } else {
    utils::browseURL(pdf_final)
  }
  
  tiempo_apertura <- reloj() - inicio
  
  cat(sprintf(
    "Solicitud de apertura: %.2f ms\n",
    tiempo_apertura
  ))
  cat("Nota: no mide el renderizado dentro del navegador.\n")
}

# 12. MOSTRAR TABLA EN RSTUDIO
if (interactive()) {
  utils::View(tabla, title = "Resultados de dxpdf")
}

cat("\nPRUEBA FINALIZADA.\n")
