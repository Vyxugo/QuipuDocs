# Run as a separate Rscript process. Never load Quipu or initialize RStudio's
# Python interpreter here; this installer must not affect the parent process.
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 4L) stop("Invalid dxpdf installer arguments.")
output <- args[[1L]]
dxpdf_version <- args[[2L]]
python_version <- args[[3L]]
libs <- strsplit(args[[4L]], .Platform$path.sep, fixed = TRUE)[[1L]]
# Args may evolve; do not silently accept missing version or output.
if (!grepl("^[0-9]+\\.[0-9]+\\.[0-9]+$", dxpdf_version) ||
    !nzchar(output)) stop("Invalid setup parameters.")
if (length(libs)) .libPaths(c(libs, .libPaths()))
Sys.unsetenv(c("RETICULATE_PYTHON", "RETICULATE_PYTHON_ENV", "VIRTUAL_ENV"))
Sys.setenv(RETICULATE_USE_MANAGED_VENV = "yes")
reticulate::py_require(
  packages = paste0("dxpdf==", dxpdf_version),
  python_version = python_version
)
config <- reticulate::py_config()
python <- config$python
if (!is.character(python) || length(python) != 1L ||
    !file.exists(python)) stop("Managed Python was not created.")
# Validate the installed binary before returning its path.
reticulate::import("dxpdf", delay_load = FALSE)
writeLines(normalizePath(python, winslash = "/", mustWork = TRUE), output)
