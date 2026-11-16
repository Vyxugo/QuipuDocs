# Funciones auxiliares compartidas por la interfaz Shiny

`%||%` <- function(a, b) {
  if (is.null(a) || length(a) == 0L || (length(a) == 1L && is.na(a))) b else a
}

es_qr <- function(x) {
  grepl("^qr($|_)", tolower(as.character(x)))
}

