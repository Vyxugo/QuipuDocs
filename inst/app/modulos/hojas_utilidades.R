# Catálogo local de hojas: solo metadatos, sin cargar registros.

qp_nombres_hojas <- function(nombres) {
  if (!is.character(nombres) || !length(nombres) ||
      anyNA(nombres) || any(!nzchar(trimws(nombres))) || anyDuplicated(nombres)) {
    stop("No se encontraron hojas con nombres válidos.", call. = FALSE)
  }
  nombres
}

qp_hojas_excel <- function(ruta, nombre_archivo, listar = readxl::excel_sheets) {
  if (!is.character(ruta) || length(ruta) != 1L || !file.exists(ruta)) {
    stop("No se encontró el archivo Excel.", call. = FALSE)
  }
  extension <- tolower(tools::file_ext(nombre_archivo))
  if (!extension %in% c("xlsx", "xls", "xlsm")) {
    stop("La selección de hojas requiere Excel.", call. = FALSE)
  }
  # Los archivos cargados por Shiny normalmente no tienen extensión.
  if (!identical(tolower(tools::file_ext(ruta)), extension)) {
    temporal <- tempfile("quipu_hojas_", fileext = paste0(".", extension))
    if (!file.copy(ruta, temporal)) {
      stop("No se pudo leer la estructura del libro Excel.", call. = FALSE)
    }
    on.exit(unlink(temporal), add = TRUE)
    ruta <- temporal
  }
  qp_nombres_hojas(listar(ruta))
}

qp_url_hojas_google_valida <- function(url) {
  is.character(url) && length(url) == 1L && !is.na(url) &&
    grepl("^https://docs\\.google\\.com/spreadsheets/d/[A-Za-z0-9_-]{10,}([/?#]|$)",
          trimws(url), perl = TRUE)
}
