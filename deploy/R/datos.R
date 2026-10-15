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
