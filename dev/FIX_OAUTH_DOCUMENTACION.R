# Correccion idempotente de documentacion OAuth en Chasqui.
# Ejecutar desde la raiz del proyecto:
# source("dev/FIX_OAUTH_DOCUMENTACION.R")
# Solo reconstruye el primer bloque roxygen de R/datos.R.

ruta <- file.path("R", "datos.R")
if (!file.exists(ruta)) {
  stop("Abre el proyecto chasqui y ejecuta el script desde su carpeta raiz.", call. = FALSE)
}

lineas <- readLines(ruta, warn = FALSE, encoding = "UTF-8")
if (!length(lineas) || !grepl("^#' Read recipients from Excel", lineas[[1L]])) {
  stop("La cabecera de R/datos.R no coincide con la version esperada.", call. = FALSE)
}

# Este proyecto documenta leer_datos() con un bloque roxygen unido a NULL.
# Es importante no confundirlo con los bloques de otras funciones del archivo.
fin <- which(trimws(lineas) == "NULL")
if (!length(fin)) stop("No se encontro el marcador NULL de leer_datos().", call. = FALSE)
fin <- fin[[1L]]
comienza_siguiente <- grep("^#' Check that the data has the columns", lineas)
comienza_siguiente <- comienza_siguiente[comienza_siguiente > fin]
if (!length(comienza_siguiente)) {
  stop("No se encontro el siguiente bloque de documentacion (validar_datos).", call. = FALSE)
}
comienza_siguiente <- comienza_siguiente[[1L]]

# Antes de validar_datos solo se permiten lineas vacias o comentarios roxygen
# sueltos, como los que pueden quedar tras insertar @param manualmente.
if (comienza_siguiente > fin + 1L) {
  intermedio <- lineas[seq.int(fin + 1L, comienza_siguiente - 1L)]
  no_comentario <- nzchar(trimws(intermedio)) & !grepl("^\\s*#'", intermedio)
  if (any(no_comentario)) {
    stop("Hay codigo inesperado entre leer_datos y validar_datos; no se modifica el archivo.",
         call. = FALSE)
  }
}

# No cambiamos la firma ni el comportamiento de leer_datos().
if (!any(grepl("^leer_datos\\s*<-\\s*function\\(", lineas))) {
  stop("No se encontro la funcion leer_datos().", call. = FALSE)
}
if (!any(grepl("sheets_token\\s*=\\s*NULL", lineas))) {
  stop("El archivo no contiene sheets_token = NULL. Comprueba el parche OAuth.",
       call. = FALSE)
}

cabecera <- c(
  "#' Read recipients from Excel, CSV or Google Sheets",
  "#'",
  "#' Reads a table with one row per document. Everything is read as text to keep",
  "#' leading zeros (\"0190\") and formats. Real Excel dates are converted to Spanish",
  "#' long dates (\"13 de octubre de 2026\"). Empty rows and columns are dropped,",
  "#' except rows containing embedded Excel cell images. Image cells are indexed",
  "#' as metadata without downloading binary resources until requested.",
  "#'",
  "#' @param fuente Path to an .xlsx, .xls or .csv file, or URL of a Google Sheet.",
  "#' @param hoja Sheet name or number.",
  "#' @param privada If `TRUE`, reads a private Google Sheet using authentication.",
  "#' @param nombre_archivo Optional original filename for temporary uploads from Shiny.",
  "#' @param sheets_images Experimental API for native Google Sheets cell-image",
  "#'   inspection using a separately configured Apps Script bridge. Default `FALSE`.",
  "#'   The Shiny workflow supports direct HTTPS image URLs as cell text.",
  "#' @param sheets_deployment_id Experimental Apps Script API deployment ID.",
  "#' @param sheets_token_provider Experimental per-user OAuth token provider.",
  "#' @param sheets_token Optional previously authorized OAuth token for private",
  "#'   Google Sheets. Prevents opening a console sign-in when supplied.",
  "#' @return data.frame with one row per document.",
  "#'",
  "#' @name leer_datos",
  "#' @usage leer_datos(",
  "#'   fuente, hoja = 1, privada = FALSE, nombre_archivo = NULL,",
  "#'   sheets_images = FALSE, sheets_deployment_id = NULL,",
  "#'   sheets_token_provider = NULL, sheets_token = NULL",
  "#' )",
  "#' @export",
  "#' @importFrom callr r_bg",
  "#' @importFrom gargle token_fetch",
  "#'",
  "#' @examples",
  "#'",
  "#' library(chasqui)",
  "#'",
  "#' datos <- data.frame(nombre = c(\"Ana\", \"Luis\"), cargo = c(\"Gerente\", \"Jefe\"))",
  "#' csv <- tempfile(fileext = \".csv\")",
  "#' utils::write.csv(datos, csv, row.names = FALSE)",
  "#'",
  "#' leer_datos(csv)",
  "NULL",
  ""
)

salida <- c(cabecera, lineas[seq.int(comienza_siguiente, length(lineas))])
# Una segunda ejecucion no cambia el archivo.
if (!identical(lineas, salida)) {
  writeLines(salida, ruta, useBytes = TRUE)
  message("Reparado R/datos.R: @name, @usage, @param sheets_token e importaciones OAuth.")
} else {
  message("R/datos.R ya esta corregido; no se modifico.")
}

message("Ejecuta ahora: devtools::document() y devtools::check()")
