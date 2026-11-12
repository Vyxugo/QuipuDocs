#' Read recipients from Excel, CSV or Google Sheets
#'
#' Reads a table with one row per document. Everything is read as text to keep
#' leading zeros ("0190") and formats. Real Excel dates are converted to Spanish
#' long dates ("13 de octubre de 2026"). Empty rows and columns are dropped,
#' except rows containing embedded Excel cell images. Image cells are indexed
#' as metadata without downloading binary resources until requested.
#'
#' @param fuente Path to an .xlsx, .xls or .csv file, or URL of a Google Sheet.
#' @param hoja Sheet name or number.
#' @param privada If `TRUE`, reads a private Google Sheet using authentication.
#' @param nombre_archivo Optional original filename for temporary uploads from Shiny.
#' @param sheets_images Experimental API for native Google Sheets cell-image
#'   inspection using a separately configured Apps Script bridge. Default `FALSE`.
#'   The Shiny workflow supports direct HTTPS image URLs as cell text.
#' @param sheets_deployment_id Experimental Apps Script API deployment ID.
#' @param sheets_token_provider Experimental per-user OAuth token provider.
#' @param sheets_token Optional previously authorized OAuth token for private
#'   Google Sheets. Prevents opening a console sign-in when supplied.
#' @return data.frame with one row per document.
#'
#' @name leer_datos
#' @usage leer_datos(
#'   fuente, hoja = 1, privada = FALSE, nombre_archivo = NULL,
#'   sheets_images = FALSE, sheets_deployment_id = NULL,
#'   sheets_token_provider = NULL, sheets_token = NULL
#' )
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

# Check column identifiers before normalization can cause silent data loss.
.comprobar_columnas <- function(datos) {
  if (!is.data.frame(datos)) stop("Los datos deben ser una tabla.", call. = FALSE)
  columnas <- normalizar_nombre(names(datos))
  if (any(!nzchar(columnas))) {
    stop("Hay columnas sin un nombre v\u00e1lido.", call. = FALSE)
  }
  duplicadas <- unique(columnas[duplicated(columnas)])
  if (length(duplicadas)) {
    stop("Los nombres de columnas se repiten al normalizarlos: ",
         paste(duplicadas, collapse = ", "), ". Renombra esas columnas.",
         call. = FALSE)
  }
  invisible(TRUE)
}

# Keep the public file reader usable with ordinary file paths while allowing
# Shiny's extensionless `datapath` with `nombre_archivo = input$archivo$name`.
leer_datos <- function(fuente, hoja = 1, privada = FALSE, nombre_archivo = NULL,
                       sheets_images = FALSE, sheets_deployment_id = NULL,
                       sheets_token_provider = NULL, sheets_token = NULL) {
  if (is.null(fuente) || !nzchar(fuente)) stop("Give a file or a URL.", call. = FALSE)
  imagenes_celda <- NULL
  filas_excel <- NULL
  filas_sheets <- NULL
  es_google <- grepl("^https?://docs\\.google\\.com/spreadsheets", fuente)
  if (es_google) {
    # Phase 5 supported path uses googlesheets4 to read cell text, including
    # HTTPS image URLs. Native CellImage / IMAGE() cell objects are not read.
    # The opt-in native bridge below is experimental, not exposed by Shiny.
    if (!isTRUE(sheets_images)) {
      if (isTRUE(privada)) {
        if (!is.null(sheets_token)) {
          # Shiny supplies the previously authorized local user credential;
          # never trigger an interactive console dialog during data loading.
          googlesheets4::gs4_auth(token = sheets_token, scopes = "spreadsheets.readonly")
        } else {
          # Preserve the documented direct R API for non-Shiny callers.
          googlesheets4::gs4_auth(cache = gargle::gargle_oauth_cache())
        }
      } else {
        googlesheets4::gs4_deauth()
      }
    }
    if (is.character(hoja) && !nzchar(hoja)) hoja <- 1
    if (isTRUE(sheets_images)) {
      # Native CellImage resources are NOT available from the Sheets REST API.
      # The bridge scans metadata only; no binary is downloaded here.
      imagenes_celda <- leer_imagenes_sheets(
        fuente, hoja = hoja, deployment_id = sheets_deployment_id,
        token_provider = sheets_token_provider)
      ultima <- attr(imagenes_celda, "sheets_last_row")
      filas_sheets <- if (ultima >= 2L) seq.int(2L, ultima) else integer()
    }
    if (isTRUE(sheets_images)) {
      # Use the same OAuth identity for the table and image index: never mix
      # a process-global googlesheets4 token with another user's image token.
      d <- .sheets_table_impl(fuente, imagenes_celda, sheets_deployment_id,
                              sheets_token_provider)
    } else {
      d <- googlesheets4::read_sheet(fuente, sheet = hoja, col_types = "c")
      d <- as.data.frame(d, stringsAsFactors = FALSE)
    }
    d[] <- lapply(d, function(col) vapply(col, function(v) if (is.null(v) || length(v) == 0) NA_character_ else as.character(v[[1]]), character(1)))
  } else {
    if (!file.exists(fuente)) stop("File not found: ", fuente, call. = FALSE)
    nombre <- nombre_archivo %||% fuente
    ext <- tolower(tools::file_ext(nombre))
    if (!ext %in% c("csv", "txt", "tsv", "xlsx", "xls", "xlsm")) {
      stop("Formato no admitido: .", ext, ". Usa Excel, CSV o TSV.", call. = FALSE)
    }
    # readxl detects the workbook type from the file name. A Shiny upload may
    # have a suffix-free name, so copy only when the actual suffix differs.
    if (ext %in% c("xlsx", "xls", "xlsm") &&
        tolower(tools::file_ext(fuente)) != ext) {
      copia <- tempfile("chasqui_excel_", fileext = paste0(".", ext))
      if (!file.copy(fuente, copia)) stop("No se pudo preparar el Excel.", call. = FALSE)
      on.exit(unlink(copia), add = TRUE)
      fuente <- copia
    }
    if (ext %in% c("csv", "txt", "tsv")) {
      l1 <- readLines(fuente, n = 1, warn = FALSE, encoding = "UTF-8")
      sep <- if (ext == "tsv") "\t" else if (lengths(regmatches(l1, gregexpr(";", l1))) > lengths(regmatches(l1, gregexpr(",", l1)))) ";" else ","
      d <- utils::read.csv(fuente, sep = sep, colClasses = "character", check.names = FALSE,
                           fileEncoding = "UTF-8-BOM", na.strings = c("", "NA"))
    } else if (ext %in% c("xlsx", "xls", "xlsm")) {
      if (is.character(hoja) && !nzchar(hoja)) hoja <- 1
      if (ext %in% c("xlsx", "xlsm")) {
        # Inspect OOXML metadata only. No media is extracted during data load.
        imagenes_celda <- leer_imagenes_excel(fuente, hoja = hoja)
        if (nrow(imagenes_celda)) {
          rango <- attr(imagenes_celda, "excel_range")
          primera <- attr(imagenes_celda, "excel_header_row")
          filas_excel <- if (is.character(rango) && nzchar(rango))
            seq.int(primera + 1L, length.out = max(0L, as.integer(sub("^.*[A-Z]", "", rango)) - primera)) else NULL
        }
      }
      if (!is.null(filas_excel) && length(filas_excel)) {
        d <- readxl::read_excel(fuente, sheet = hoja, col_types = "text", range = rango)
      } else {
        d <- readxl::read_excel(fuente, sheet = hoja, col_types = "text")
      }
      d <- as.data.frame(d, stringsAsFactors = FALSE, check.names = FALSE)
      g <- suppressMessages(suppressWarnings(
        if (!is.null(filas_excel) && length(filas_excel))
          readxl::read_excel(fuente, sheet = hoja, range = rango)
        else readxl::read_excel(fuente, sheet = hoja)))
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
  if (!ncol(d)) stop("El archivo no contiene columnas v\u00e1lidas.", call. = FALSE)
  .comprobar_columnas(d)
  filas_origen <- if (es_google) filas_sheets else filas_excel
  if (!is.null(imagenes_celda) && nrow(imagenes_celda) &&
      !is.null(filas_origen) && length(filas_origen) == nrow(d)) {
    # Excel may cache an in-cell image as 0 or #VALUE!: neither is text.
    for (k in seq_len(nrow(imagenes_celda))) {
      j <- imagenes_celda$column[[k]]
      i <- match(imagenes_celda$row[[k]], filas_origen)
      if (!is.na(i) && j <= ncol(d)) d[[j]][[i]] <- NA_character_
    }
  }
  vacia <- apply(d, 1, function(f) all(is.na(f) | !nzchar(trimws(as.character(f)))))
  if (!is.null(imagenes_celda) && nrow(imagenes_celda)) {
    if (is.null(filas_origen) || length(filas_origen) != nrow(d))
      stop("Could not align embedded images with spreadsheet rows.", call. = FALSE)
    # A row containing ONLY a picture is still one document/record.
    vacia[filas_origen %in% imagenes_celda$row] <- FALSE
  }
  d <- d[!vacia, , drop = FALSE]
  if (!is.null(imagenes_celda) && nrow(imagenes_celda)) {
    restantes <- filas_origen[!vacia]
    imagenes_celda$data_row <- match(imagenes_celda$row, restantes)
    attr(d, "chasqui_embedded_images") <- imagenes_celda
    if (!es_google) attr(d, "chasqui_excel_file") <- normalizePath(fuente, mustWork = TRUE)
    if (es_google) attr(d, "chasqui_sheets_rows") <- restantes
    else attr(d, "chasqui_excel_rows") <- restantes
  }
  rownames(d) <- NULL
  d
}

validar_datos <- function(datos, campos) {
  .comprobar_columnas(datos)
  cols <- normalizar_nombre(names(datos))
  automaticos <- c("hoy", "n")
  campos <- setdiff(normalizar_nombre(campos), automaticos)
  faltan <- setdiff(campos, cols)
  list(ok = length(faltan) == 0, faltan = faltan, sobran = setdiff(cols, campos))
}

valores_fila <- function(datos, i) {
  .comprobar_columnas(datos)
  if (length(i) != 1L || is.na(i) || i < 1L || i > nrow(datos)) {
    stop("El \u00edndice de la fila no es v\u00e1lido.", call. = FALSE)
  }
  fila <- as.list(datos[i, , drop = FALSE])
  names(fila) <- normalizar_nombre(names(fila))
  fila <- lapply(fila, function(v) {
    v <- v[[1]]
    if (inherits(v, c("Date", "POSIXt"))) return(fecha_es(v))
    if (is.na(v)) "" else trimws(as.character(v))
  })
  # Metadata is attached separately, leaving ordinary text/QR values intact.
  refs <- attr(datos, "chasqui_image_refs")
  if (is.data.frame(refs) && nrow(refs)) {
    seleccion <- refs[!is.na(refs$data_row) & refs$data_row == i, , drop = FALSE]
    if (nrow(seleccion)) {
      archivo <- attr(datos, "chasqui_excel_file")
      attr(fila, "chasqui_image_refs") <- stats::setNames(
        lapply(seq_len(nrow(seleccion)), function(k)
          list(xlsx_file = archivo, media_part = seleccion$media_part[[k]])),
        seleccion$field)
    }
  }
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
  .comprobar_columnas(d)
  vacia <- apply(d, 1, function(f) all(is.na(f)))
  d <- d[!vacia, , drop = FALSE]; rownames(d) <- NULL
  d
}
# Keep Excel in-cell image provenance when selecting a subset for preview or test.
.filtrar_datos_imagenes <- function(datos, filas) {
  if (is.null(datos) || is.null(filas)) return(datos)
  origem <- attr(datos, "chasqui_embedded_images")
  arquivo <- attr(datos, "chasqui_excel_file")
  out <- datos[filas, , drop = FALSE]
  if (is.data.frame(origem) && nrow(origem)) {
    novos <- origem
    novos$data_row <- match(novos$data_row, filas)
    novos <- novos[!is.na(novos$data_row), , drop = FALSE]
    attr(out, "chasqui_embedded_images") <- novos
    attr(out, "chasqui_excel_file") <- arquivo
  }
  out
}
