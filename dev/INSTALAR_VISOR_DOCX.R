# Optional, one-time build step (run in project root, before devtools::install()).
# Requires internet only on the DEVELOPER's machine; the running Shiny app
# will use local vendored scripts and never fetch document viewers from a CDN.
# The viewer is optional; Quick and PDF modes remain available if absent.
assets <- list(
  "jszip.min.js" = "https://cdn.jsdelivr.net/npm/jszip@3.10.1/dist/jszip.min.js",
  "docx-preview.min.js" = "https://cdn.jsdelivr.net/npm/docx-preview@0.4.1/dist/docx-preview.min.js"
)
destination <- file.path("inst", "app", "www", "vendor")
if (!file.exists("DESCRIPTION")) stop("Run from the Chasqui project root.")
dir.create(destination, showWarnings = FALSE, recursive = TRUE)
for (name in names(assets)) {
  file <- file.path(destination, name)
  temporary <- tempfile(fileext = ".js")
  utils::download.file(assets[[name]], temporary, mode = "wb", quiet = FALSE)
  if (!file.exists(temporary) || file.info(temporary)$size < 10000L)
    stop("The vendor file is missing or unexpectedly short: ", name)
  if (!file.copy(temporary, file, overwrite = TRUE))
    stop("Cannot install the vendor asset: ", name)
  message("Installed ", file, " (", file.info(file)$size, " bytes)")
  unlink(temporary)
}
licenses <- list(
  "jszip.LICENSE" = "https://cdn.jsdelivr.net/npm/jszip@3.10.1/LICENSE.markdown",
  "docx-preview.LICENSE" = "https://cdn.jsdelivr.net/npm/docx-preview@0.4.1/LICENSE"
)
for (name in names(licenses)) {
  file <- file.path(destination, name)
  utils::download.file(licenses[[name]], file, mode = "wb", quiet = FALSE)
  if (!file.exists(file) || file.info(file)$size < 200L)
    stop("Missing third-party license file: ", name)
}
message("Viewer and third-party licenses installed for offline use.")
