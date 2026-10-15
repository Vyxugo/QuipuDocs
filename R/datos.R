#' Read recipients from Excel, CSV or Google Sheets
#'
#' Reads a table with one row per document. Everything is read as text to keep
#' leading zeros ("0190") and formats. Real Excel dates are converted to Spanish
#' long dates ("13 de octubre de 2026"). Empty rows and columns are dropped.
#'
#' @param fuente Path to a .xlsx, .xls or .csv file, or URL of a Google Sheet.
#' @param hoja Sheet name or number.
#' @param privada If `TRUE`, opens the Google sign-in (private sheets).
#' @return data.frame with one row per document.
#'
#' @name leer_datos
#' @usage leer_datos(fuente, hoja = 1, privada = FALSE)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' datos <- data.frame(nombre = c("Ana", "Luis"), cargo = c("Gerente", "Jefe"))
#' csv <- tempfile(fileext = ".csv")
#' utils::write.csv(datos, csv, row.names = FALSE)
#'
#' leer_datos(csv)
NULL

#' Check that the data has the columns a template needs
#'
#' Compares the template fields with the table columns (names are normalized with
#' `normalizar_nombre()`). The automatic fields `hoy` and `n` are ignored.
#'
#' @param datos data.frame.
#' @param campos Template fields (see `campos_plantilla()`).
#' @return List with `ok`, `faltan` (fields without a column) and `sobran`
#'   (unused columns).
#'
#' @name validar_datos
#' @usage validar_datos(datos, campos)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' datos <- data.frame(nombre = c("Ana", "Luis"), cargo = c("Gerente", "Jefe"))
#'
#' validar_datos(datos, c("nombre", "cargo", "ciudad"))
NULL

#' Values of one row, ready to fill a template
#'
#' Returns the row as a named list with normalized names. Dates become Spanish
#' long dates and missing values become empty strings. The fields `hoy` (today's
#' date) and `n` (row number) are added.
#'
#' @param datos data.frame.
#' @param i Row number.
#' @return Named list of character values.
#'
#' @name valores_fila
#' @usage valores_fila(datos, i)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' datos <- data.frame(nombre = c("Ana", "Luis"), cargo = c("Gerente", "Jefe"))
#'
#' valores_fila(datos, 1)
NULL

#' Create a model Excel file for a template
#'
#' Writes an .xlsx with one empty column per field and empty example rows. The
#' fields `hoy` and `n` are not included.
#'
#' @param campos Column names.
#' @param archivo Path of the .xlsx to create.
#' @param filas Number of empty example rows.
#' @return The path `archivo`, invisibly.
#'
#' @name excel_modelo
#' @usage excel_modelo(campos, archivo, filas = 3)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' excel_modelo(c("nombre", "cargo"), tempfile(fileext = ".xlsx"))
NULL

#' Convert a table pasted from Excel or Google Sheets into a data.frame
#'
#' Reads tab-separated text whose first line holds the column names. Everything
#' is read as text and empty rows are dropped.
#'
#' @param texto Copied text (columns separated by tabs, first row = headers).
#' @return data.frame.
#'
#' @name datos_desde_texto
#' @usage datos_desde_texto(texto)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' tab <- intToUtf8(9)
#' nl <- intToUtf8(10)
#'
#' datos_desde_texto(paste0("nombre", tab, "cargo", nl, "Ana", tab, "Gerente"))
NULL

leer_datos <- function(fuente, hoja = 1, privada = FALSE) {
  if (is.null(fuente) || !nzchar(fuente)) stop("Give a file or a URL.", call. = FALSE)
  es_google <- grepl("^https?://docs\\.google\\.com/spreadsheets", fuente)
  if (es_google) {
    if (isTRUE(privada)) googlesheets4::gs4_auth() else googlesheets4::gs4_deauth()
    if (is.character(hoja) && !nzchar(hoja)) hoja <- 1
    d <- googlesheets4::read_sheet(fuente, sheet = hoja, col_types = "c")
    d <- as.data.frame(d, stringsAsFactors = FALSE)
    d[] <- lapply(d, function(col) vapply(col, function(v) if (is.null(v) || length(v) == 0) NA_character_ else as.character(v[[1]]), character(1)))
  } else {
    if (!file.exists(fuente)) stop("File not found: ", fuente, call. = FALSE)
    ext <- tolower(tools::file_ext(fuente))
    if (ext %in% c("csv", "txt", "tsv")) {
      l1 <- readLines(fuente, n = 1, warn = FALSE, encoding = "UTF-8")
      sep <- if (ext == "tsv") "\t" else if (lengths(regmatches(l1, gregexpr(";", l1))) > lengths(regmatches(l1, gregexpr(",", l1)))) ";" else ","
      d <- utils::read.csv(fuente, sep = sep, colClasses = "character", check.names = FALSE,
                           fileEncoding = "UTF-8-BOM", na.strings = c("", "NA"))
    } else if (ext %in% c("xlsx", "xls", "xlsm")) {
      if (is.character(hoja) && !nzchar(hoja)) hoja <- 1
      d <- readxl::read_excel(fuente, sheet = hoja, col_types = "text")
      d <- as.data.frame(d, stringsAsFactors = FALSE, check.names = FALSE)
      g <- suppressMessages(suppressWarnings(readxl::read_excel(fuente, sheet = hoja)))
      for (j in seq_along(g)) {
        if (j <= ncol(d) && inherits(g[[j]], c("POSIXct", "Date")) && nrow(g) == nrow(d)) {
          d[[j]] <- fecha_es(as.Date(g[[j]]))
          d[[j]][d[[j]] == ""] <- NA_character_
        }
      }
    } else {
      stop("Unsupported format: .", ext, " (use xlsx, xls or csv).", call. = FALSE)
    }
  }
  names(d) <- trimws(names(d))
  d <- d[, !is.na(names(d)) & nzchar(names(d)) & !grepl("^\\.\\.\\.[0-9]+$", names(d)), drop = FALSE]
  vacia <- apply(d, 1, function(f) all(is.na(f) | !nzchar(trimws(as.character(f)))))
  d <- d[!vacia, , drop = FALSE]
  rownames(d) <- NULL
  d
}

validar_datos <- function(datos, campos) {
  cols <- normalizar_nombre(names(datos))
  automaticos <- c("hoy", "n")
  campos <- setdiff(normalizar_nombre(campos), automaticos)
  faltan <- setdiff(campos, cols)
  list(ok = length(faltan) == 0, faltan = faltan, sobran = setdiff(cols, campos))
}

valores_fila <- function(datos, i) {
  fila <- as.list(datos[i, , drop = FALSE])
  names(fila) <- normalizar_nombre(names(fila))
  fila <- fila[!duplicated(names(fila))]
  fila <- lapply(fila, function(v) {
    v <- v[[1]]
    if (inherits(v, c("Date", "POSIXt"))) return(fecha_es(v))
    if (is.na(v)) "" else trimws(as.character(v))
  })
  fila$hoy <- fecha_es(Sys.Date())
  fila$n <- as.character(i)
  fila
}

excel_modelo <- function(campos, archivo, filas = 3) {
  campos <- setdiff(campos, c("hoy", "n"))
  if (!length(campos)) campos <- "nombre"
  d <- as.data.frame(matrix("", nrow = filas, ncol = length(campos)), stringsAsFactors = FALSE)
  names(d) <- campos
  writexl::write_xlsx(d, archivo)
  invisible(archivo)
}

datos_desde_texto <- function(texto) {
  if (is.null(texto) || !nzchar(trimws(texto))) stop("Paste the table first (with headers).", call. = FALSE)
  d <- utils::read.delim(text = texto, colClasses = "character", check.names = FALSE,
                         na.strings = c("", "NA"), quote = "", strip.white = TRUE)
  vacia <- apply(d, 1, function(f) all(is.na(f)))
  d <- d[!vacia, , drop = FALSE]; rownames(d) <- NULL
  d
}