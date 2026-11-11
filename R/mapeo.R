#' Propose which column feeds each field
#'
#' If a column has the same name as the field (ignoring case and accents) it is
#' used; otherwise the field is left to be typed by hand. A QR field
#' (`{{qr_...}}`) without its own column takes the column `enlace`, `link` or
#' `url` if it exists.
#'
#' @param campos Template fields.
#' @param columnas Column names of the table (can be `NULL`).
#' @return Named vector: for each field, the column name or `"__manual__"`.
#'
#' @name mapeo_automatico
#' @usage mapeo_automatico(campos, columnas = NULL)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' mapeo_automatico(c("nombre", "cargo", "qr_enlace"), c("Nombre", "Cargo", "Enlace"))
NULL

#' Apply the mapping and return the table ready to generate
#'
#' Builds one column per field, taking values from table columns, fixed text or
#' today's date. Other columns of `datos` are kept (they can be used for file
#' names).
#'
#' @param datos data.frame read with `leer_datos()` (or `NULL` if everything is
#'   typed by hand).
#' @param campos Template fields.
#' @param mapeo Named list, one element per field. Each element is `list(origen =
#'   "columna", valor = "ColumnName")`, `list(origen = "manual", valor = "fixed
#'   text")` or `list(origen = "hoy")` (today's date in Spanish).
#' @return data.frame with one column per field. If no field uses columns, it has
#'   a single row (one document).
#'
#' @name mapear_datos
#' @usage mapear_datos(datos, campos, mapeo)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' datos <- data.frame(nombre = c("Ana", "Luis"), cargo = c("Gerente", "Jefe"))
#' mapeo <- list(nombre = list(origen = "columna", valor = "nombre"),
#'               fecha = list(origen = "hoy"))
#'
#' mapear_datos(datos, c("nombre", "fecha"), mapeo)
NULL

#' Save the mapping and the text design
#'
#' Writes the mapping and the design elements to a .json file so they do not have
#' to be repeated next time.
#'
#' @param mapeo Named list, see `mapear_datos()`.
#' @param elementos Text design of an image template (can be `list()`).
#' @param archivo Path of the .json file.
#' @return The path `archivo`, invisibly.
#'
#' @name guardar_config
#' @usage guardar_config(mapeo, elementos = list(), archivo)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' mapeo <- list(nombre = list(origen = "columna", valor = "nombre"))
#'
#' guardar_config(mapeo, archivo = tempfile(fileext = ".json"))
NULL

#' Read a configuration saved with `guardar_config()`
#'
#' Reads the .json file and rebuilds the design elements with `diseno_imagen()`.
#'
#' @param archivo Path of the .json file.
#' @return List with `mapeo` and `elementos`.
#'
#' @name leer_config
#' @usage leer_config(archivo)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' mapeo <- list(nombre = list(origen = "columna", valor = "nombre"))
#' archivo <- tempfile(fileext = ".json")
#' guardar_config(mapeo, archivo = archivo)
#'
#' leer_config(archivo)
NULL

.MANUAL <- "__manual__"

mapeo_automatico <- function(campos, columnas = NULL) {
  campos <- normalizar_nombre(campos)
  if (is.null(columnas) || !length(columnas)) return(stats::setNames(rep(.MANUAL, length(campos)), campos))
  nc <- normalizar_nombre(columnas)
  idx <- match(campos, nc)
  for (i in which(is.na(idx) & es_campo_qr(campos))) {
    cand <- unique(c(sub("^qr_?", "", campos[i]), "enlace", "enlaces", "link", "links", "url", "web"))
    j <- match(cand[nzchar(cand)], nc); j <- j[!is.na(j)]
    if (length(j)) idx[i] <- j[1]
  }
  stats::setNames(ifelse(is.na(idx), .MANUAL, columnas[idx]), campos)
}

mapear_datos <- function(datos, campos, mapeo) {
  if (!is.null(datos)) .comprobar_columnas(datos)
  campos <- setdiff(normalizar_nombre(campos), c("hoy", "n"))
  names(mapeo) <- normalizar_nombre(names(mapeo))
  tiene <- !is.null(datos) && nrow(datos) > 0
  m_de <- function(x) { m <- mapeo[[x]]; if (is.null(m)) list(origen = "manual", valor = "") else m }
  usa_col <- function(x) { m <- m_de(x); tiene && identical(m$origen, "columna") && m$valor %in% names(datos) }
  n <- if (tiene && any(vapply(campos, usa_col, logical(1)))) nrow(datos) else 1L
  out <- list()
  for (x in campos) {
    m <- m_de(x)
    out[[x]] <- if (usa_col(x)) as.character(datos[[m$valor]])
    else if (identical(m$origen, "hoy")) rep(fecha_es(Sys.Date()), n)
    else rep(as.character(m$valor %||% ""), n)
  }
  if (!length(out)) out[[".vacio"]] <- rep("", n)
  res <- as.data.frame(out, stringsAsFactors = FALSE, check.names = FALSE)
  if (tiene && nrow(datos) == n) {
    resto <- datos[, !(normalizar_nombre(names(datos)) %in% campos), drop = FALSE]
    if (ncol(resto)) res <- cbind(res, resto)
  }
  rownames(res) <- NULL
  imagenes <- attr(datos, "chasqui_embedded_images")
  if (is.data.frame(imagenes) && nrow(imagenes)) {
    refs <- list()
    for (campo in campos) {
      if (!usa_col(campo)) next
      fuente <- m_de(campo)$valor
      columna <- match(fuente, names(datos))
      imagenes_campo <- imagenes[
        imagenes$column == columna & imagenes$status == "available" &
          !is.na(imagenes$data_row), , drop = FALSE]
      if (nrow(imagenes_campo)) {
        imagenes_campo$field <- campo
        refs[[length(refs) + 1L]] <- imagenes_campo
      }
    }
    if (length(refs)) {
      attr(res, "chasqui_image_refs") <- do.call(rbind, refs)
      attr(res, "chasqui_excel_file") <- attr(datos, "chasqui_excel_file")
    }
  }
  res
}

guardar_config <- function(mapeo, elementos = list(), archivo) {
  elementos <- .normalizar_elementos_diseno(elementos)
  jsonlite::write_json(list(version = 1, mapeo = mapeo, elementos = elementos), archivo,
                       auto_unbox = TRUE, pretty = TRUE)
  invisible(archivo)
}

leer_config <- function(archivo) {
  x <- jsonlite::read_json(archivo, simplifyVector = FALSE)
  els <- .normalizar_elementos_diseno(lapply(x$elementos %||% list(),
    .leer_elemento_diseno))
  list(mapeo = x$mapeo %||% list(), elementos = els)
}