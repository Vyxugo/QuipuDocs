# Shared Quipu Shiny initialization.

# Only attach the two packages used by the UI/server. All document-processing
# functions are provided by the installed quipu package (single source).
suppressPackageStartupMessages({
  library(shiny)
  library(QuipuDocs)
})

# Desktop-only Google OAuth helpers, bundled inside the installed application.
source(file.path(system.file("app", package = "QuipuDocs"), "google_auth.R"),
       local = TRUE)
source(file.path(system.file("app", package = "QuipuDocs"),
                 "modules", "sheet_utils.R"), local = TRUE)

# Internal Shiny UI constants. These are not data-processing responsibilities.
.hidden_fields <- c("hoy", "n")
SOURCE_MANUAL <- "__manual__"
SOURCE_TODAY <- "__hoy__"
SOURCE_DATE <- "__fecha__"

source(file.path(system.file("app", package = "QuipuDocs"),
                 "modules", "ui_helpers.R"), local = TRUE)

