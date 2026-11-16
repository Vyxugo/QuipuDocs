# Quipu - inicialización compartida de la aplicación
#
# Only attach the two packages used by the UI/server. All document-processing
# functions are provided by the installed quipu package (single source).
suppressPackageStartupMessages({
  library(shiny)
  library(quipu)
})

# Desktop-only Google OAuth helpers, bundled inside the installed application.
source(file.path(system.file("app", package = "quipu"), "google-auth.R"),
       local = TRUE)
source(file.path(system.file("app", package = "quipu"),
                 "modulos", "hojas_utilidades.R"), local = TRUE)

# Internal Shiny UI constants. These are not data-processing responsibilities.
.oculto <- c("hoy", "n")
MANUAL <- "__manual__"
HOY <- "__hoy__"
FECHA <- "__fecha__"

source(file.path(system.file("app", package = "quipu"),
                 "modulos", "auxiliares_interfaz.R"), local = TRUE)

# Fase 7: no se leen ni modifican las preferencias antiguas de
# Word COM/LibreOffice (ruta histórica chasqui/pdf-engine.json).
# dxpdf es siempre el motor para documentos Word.
