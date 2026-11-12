# Chasqui - shared application initialization
#
# Only attach the two packages used by the UI/server. All document-processing
# functions are provided by the installed chasqui package (single source).
suppressPackageStartupMessages({
  library(shiny)
  library(chasqui)
})

# Desktop-only Google OAuth helpers, bundled inside the installed application.
source(file.path(system.file("app", package = "chasqui"), "google-auth.R"),
       local = TRUE)

# Internal Shiny UI constants. These are not data-processing responsibilities.
.oculto <- c("hoy", "n")
MANUAL <- "__manual__"
HOY <- "__hoy__"
FECHA <- "__fecha__"

`%||%` <- function(a, b) {
  if (is.null(a) || length(a) == 0L || (length(a) == 1L && is.na(a))) b else a
}

es_qr <- function(x) {
  grepl("^qr($|_)", tolower(as.character(x)))
}
