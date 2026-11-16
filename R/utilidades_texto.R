#' Normalize a field or column name
#'
#' Lowercase, no accents, spaces as underscores. This way the column "Cargo del
#' firmante" matches the field `{{cargo_del_firmante}}`.
#'
#' @param x Character vector.
#' @return Character vector of normalized names.
#'
#' @name normalizar_nombre
#' @usage normalizar_nombre(x)
#' @export
#'
#' @examples
#'
#' library(quipu)
#'
#' normalizar_nombre("Cargo del firmante")
NULL

#' Date in Spanish
#'
#' Converts dates to "13 de octubre de 2026" without depending on the system
#' language.
#'
#' @param x Date, POSIXct or text in ISO format (YYYY-MM-DD).
#' @param formato "largo" (13 de octubre de 2026) or "corto" (13/10/2026).
#' @return Character vector (empty string for missing dates).
#'
#' @name fecha_es
#' @usage fecha_es(x, formato = c("largo", "corto"))
#' @export
#'
#' @examples
#'
#' library(quipu)
#'
#' fecha_es(as.Date("2026-10-13"))
NULL

#' Fields `{{...}}` present in a text
#'
#' Finds every field in the text and returns its normalized name.
#'
#' @param texto Character vector.
#' @return Normalized field names, without repeats.
#'
#' @name campos_en_texto
#' @usage campos_en_texto(texto)
#' @export
#'
#' @examples
#'
#' library(quipu)
#'
#' campos_en_texto("Estimado {{nombre}}, cargo: {{cargo}}")
NULL

#' Replace the fields `{{...}}` of a text
#'
#' Each field is replaced by the value with the same normalized name. Fields
#' without a value become empty strings.
#'
#' @param texto Text with fields.
#' @param valores Named list or vector.
#' @return Character vector with the fields replaced.
#'
#' @name rellenar_texto
#' @usage rellenar_texto(texto, valores)
#' @export
#'
#' @examples
#'
#' library(quipu)
#'
#' rellenar_texto("Estimado {{nombre}}", list(nombre = "Ana"))
NULL

#' Copy the example files to a folder
#'
#' Gives access to the example files of the Quipu package (Word letter, certificate,
#' Excel).
#'
#' @param destino Folder where to copy them. If `NULL`, only the internal path is
#'   returned.
#' @return Path of the folder with the examples.
#'
#' @name quipu_ejemplos
#' @aliases chasqui_ejemplos
#' @usage quipu_ejemplos(destino = NULL)
#' @usage chasqui_ejemplos(destino = NULL)
#' @export
#'
#' @examples
#'
#' library(quipu)
#'
#' quipu_ejemplos()
NULL

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.na(a))) b else a

.patron_campo <- "\\{\\{\\s*([^{}]+?)\\s*\\}\\}"

normalizar_nombre <- function(x) {
  x <- as.character(x)
  x <- chartr("\u00e1\u00e9\u00ed\u00f3\u00fa\u00fc\u00f1\u00c1\u00c9\u00cd\u00d3\u00da\u00dc\u00d1",
              "aeiouunaeiouun", x)
  x <- tolower(trimws(x))
  x <- gsub("[^a-z0-9]+", "_", x)
  gsub("^_+|_+$", "", x)
}

fecha_es <- function(x, formato = c("largo", "corto")) {
  formato <- match.arg(formato)
  meses <- c("enero", "febrero", "marzo", "abril", "mayo", "junio", "julio",
             "agosto", "septiembre", "octubre", "noviembre", "diciembre")
  if (is.character(x)) x <- as.Date(x)
  x <- as.Date(x)
  d <- as.integer(format(x, "%d")); m <- as.integer(format(x, "%m")); a <- format(x, "%Y")
  out <- if (formato == "largo") paste0(d, " de ", meses[m], " de ", a) else format(x, "%d/%m/%Y")
  out[is.na(x)] <- ""
  out
}

campos_en_texto <- function(texto) {
  m <- regmatches(texto, gregexpr(.patron_campo, texto, perl = TRUE))
  m <- unlist(m)
  if (!length(m)) return(character())
  unique(normalizar_nombre(sub(.patron_campo, "\\1", m, perl = TRUE)))
}

rellenar_texto <- function(texto, valores) {
  valores <- as.list(valores)
  names(valores) <- normalizar_nombre(names(valores))
  vapply(texto, function(t) {
    m <- gregexpr(.patron_campo, t, perl = TRUE)
    ms <- regmatches(t, m)[[1]]
    if (!length(ms)) return(t)
    for (campo in unique(ms)) {
      clave <- normalizar_nombre(sub(.patron_campo, "\\1", campo, perl = TRUE))
      val <- valores[[clave]]
      val <- if (is.null(val) || is.na(val)) "" else as.character(val)
      t <- gsub(campo, val, t, fixed = TRUE)
    }
    t
  }, character(1), USE.NAMES = FALSE)
}

limpiar_archivo <- function(x, max = 90) {
  x <- gsub("[\\\\/:*?\"<>|\r\n\t]+", " ", x)
  x <- gsub("\\s+", "_", trimws(x))
  x <- gsub("_+", "_", x)
  x <- substr(x, 1, max)
  if (!nzchar(x)) x <- "documento"
  x
}

nombres_unicos <- function(x) {
  out <- x
  vistos <- list()
  for (i in seq_along(x)) {
    k <- tolower(x[i]); n <- (vistos[[k]] %||% 0) + 1; vistos[[k]] <- n
    if (n > 1) out[i] <- paste0(x[i], "_", n)
  }
  out
}

#' @rdname quipu_ejemplos
#' @export
quipu_ejemplos <- function(destino = NULL) {
  origen <- system.file("plantillas", package = "quipu")
  if (!nzchar(origen)) stop("The package examples were not found.", call. = FALSE)
  if (is.null(destino)) return(origen)
  dir.create(destino, showWarnings = FALSE, recursive = TRUE)
  file.copy(list.files(origen, full.names = TRUE), destino, overwrite = TRUE)
  message("Examples copied to: ", normalizePath(destino))
  invisible(normalizePath(destino))
}
# Historical public alias retained for existing R scripts.
#' @rdname quipu_ejemplos
#' @export
chasqui_ejemplos <- function(destino = NULL) quipu_ejemplos(destino)
