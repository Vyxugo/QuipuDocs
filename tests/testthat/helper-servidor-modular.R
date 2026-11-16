# Lectura del servidor y de los módulos nuevos para pruebas estructurales

.codigo_servidor_modular <- function() {
  servidor <- system.file("app", "server.R", package = "quipu", mustWork = TRUE)
  lineas <- readLines(servidor, warn = FALSE, encoding = "UTF-8")
  modulos <- c("google_autenticacion", "datos_importacion",
    "configuracion_pdf", "previsualizacion_pdf", "previsualizacion_certificados")
  codigo <- character()
  for (linea in lineas) {
    patron <- '^  cargar_modulo_servidor\\("([^"]+)"\\)$'
    coincidencia <- regmatches(linea, regexec(patron, linea))[[1L]]
    if (length(coincidencia) == 2L && coincidencia[[2L]] %in% modulos) {
      ruta <- system.file("app", "modulos", "servidor",
        paste0(coincidencia[[2L]], ".R"), package = "quipu", mustWork = TRUE)
      codigo_modulo <- readLines(ruta, warn = FALSE, encoding = "UTF-8")
      codigo <- c(codigo, ifelse(nzchar(codigo_modulo),
        paste0("  ", codigo_modulo), ""))
    } else {
      codigo <- c(codigo, linea)
    }
  }
  paste(codigo, collapse = "\n")
}
