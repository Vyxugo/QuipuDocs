# Archivos temporales y recursos de la sesión

# Caché de imágenes exclusiva de cada sesión.
image_cache <- NULL
obtener_cache_imagenes <- function() {
  if (is.null(image_cache)) {
    image_cache <<- crear_cache_imagenes()
    registrar_temporal(image_cache)
  }
  image_cache
}

# Limpieza de los archivos temporales al cerrar la sesión.
archivos_sesion <- character()
registrar_temporal <- function(rutas) {
  archivos_sesion <<- c(archivos_sesion, rutas)
  invisible(rutas)
}
session$onSessionEnded(function() {
  unlink(unique(c(archivos_sesion, preview_dir)), recursive = TRUE, force = TRUE)
})

# Se conserva la extensión del archivo subido para reconocer su formato.
guardar_archivo_subido <- function(subida, admitidas) {
  req(subida)
  ext <- tolower(tools::file_ext(subida$name))
  if (!ext %in% admitidas) {
    stop("Formato no admitido: ", subida$name, call. = FALSE)
  }
  destino <- tempfile("quipu_plantilla_", fileext = paste0(".", ext))
  if (!file.copy(subida$datapath, destino)) {
    stop("No se pudo leer el archivo cargado.", call. = FALSE)
  }
  registrar_temporal(destino)
  destino
}
