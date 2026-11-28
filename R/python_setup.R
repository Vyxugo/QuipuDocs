# Manage dxpdf outside the R process so other reticulate sessions are unaffected.

.dxpdf_config_dir <- function() {
  directory <- getOption("quipu.dxpdf_config_dir", tools::R_user_dir("QuipuDocs", "config"))
  if (!is.character(directory) || length(directory) != 1L ||
      is.na(directory) || !nzchar(directory)) {
    stop("Invalid quipu.dxpdf_config_dir option.", call. = FALSE)
  }
  directory
}

.dxpdf_config_file <- function() {
  file.path(.dxpdf_config_dir(), "dxpdf-python.txt")
}

.dxpdf_managed_python <- function() {
  path <- .dxpdf_config_file()
  if (!file.exists(path)) return("")
  python <- tryCatch(readLines(path, n = 1L, warn = FALSE), error = function(e) "")
  if (length(python) != 1L || !nzchar(python) || !file.exists(python) ||
      dir.exists(python)) return("")
  normalizePath(python, winslash = "/", mustWork = TRUE)
}

.dxpdf_rscript <- function() {
  name <- if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript"
  candidates <- c(file.path(R.home("bin"), name),
                  unname(Sys.which("Rscript")))
  available <- candidates[nzchar(candidates) & file.exists(candidates)]
  if (!length(available)) stop("Rscript executable was not found.", call. = FALSE)
  available[[1L]]
}

.dxpdf_installer_script <- function() {
  script <- system.file("python", "setup_dxpdf.R", package = "QuipuDocs")
  if (!nzchar(script)) {
    # Also support development source trees loaded with pkgload.
    script <- file.path("inst", "python", "setup_dxpdf.R")
  }
  if (!file.exists(script)) stop("Bundled dxpdf installer is missing.", call. = FALSE)
  normalizePath(script, winslash = "/", mustWork = TRUE)
}

.start_dxpdf_setup <- function() {
  if (!requireNamespace("reticulate", quietly = TRUE)) {
    stop("The R package reticulate is required for Python setup.", call. = FALSE)
  }
  temp_dir <- tempfile("quipu_dxpdf_setup_")
  dir.create(temp_dir, recursive = TRUE)
  result_file <- file.path(temp_dir, "python.txt")
  stdout_file <- file.path(temp_dir, "stdout.log")
  stderr_file <- file.path(temp_dir, "stderr.log")

  version <- getOption("quipu.dxpdf_version", "0.8.1")
  if (!is.character(version) || length(version) != 1L || is.na(version) ||
      !grepl("^[0-9]+\\.[0-9]+\\.[0-9]+$", version)) {
    stop("Invalid quipu.dxpdf_version option.", call. = FALSE)
  }
  python_version <- "3.12"
  libs <- paste(.libPaths(), collapse = .Platform$path.sep)
  process <- tryCatch(processx::process$new(
    command = .dxpdf_rscript(),
    args = c("--vanilla", .dxpdf_installer_script(), result_file,
             version, python_version, libs),
    stdout = stdout_file, stderr = stderr_file,
    windows_hide_window = TRUE, cleanup_tree = TRUE
  ), error = function(e) {
    unlink(temp_dir, recursive = TRUE, force = TRUE)
    stop(e)
  })
  list(process = process, temp_dir = temp_dir, result_file = result_file,
       stdout_file = stdout_file, stderr_file = stderr_file,
       version = version, started_at = Sys.time())
}

.finish_dxpdf_setup <- function(task) {
  on.exit(unlink(task$temp_dir, recursive = TRUE, force = TRUE), add = TRUE)
  status <- task$process$get_exit_status()
  result <- if (file.exists(task$result_file))
    tryCatch(readLines(task$result_file, n = 1L, warn = FALSE),
             error = function(e) character()) else character()
  if (!identical(status, 0L) || length(result) != 1L ||
      !nzchar(result) || !file.exists(result)) {
    lines <- if (file.exists(task$stderr_file))
      tryCatch(readLines(task$stderr_file, warn = FALSE), error = function(e) character())
    else character()
    detail <- if (length(lines)) paste(utils::tail(lines, 8L), collapse = "\n") else
      paste("Installer exited with status", status)
    stop(paste("Python/dxpdf setup failed:", detail), call. = FALSE)
  }
  python <- normalizePath(result, winslash = "/", mustWork = TRUE)
  # The interpreter returned by reticulate must also work in a subprocess.
  probe <- tryCatch(processx::run(
    python,
    c("-c", paste0(
      "import dxpdf, importlib.metadata as m; ",
      "assert callable(dxpdf.convert_file); ",
      "assert m.version('dxpdf') == '", task$version, "'")),
    timeout = 30000, cleanup_tree = TRUE,
    windows_hide_window = TRUE, error_on_status = FALSE
  ), error = identity)
  if (inherits(probe, "error") || !identical(probe$status, 0L)) {
    stop("The prepared Python failed the independent dxpdf verification.",
         call. = FALSE)
  }
  directory <- .dxpdf_config_dir()
  dir.create(directory, recursive = TRUE, showWarnings = FALSE)
  if (!dir.exists(directory)) stop("Could not create the Quipu config directory.",
                                   call. = FALSE)
  # A verified path is committed only after successful installation and probe.
  target <- .dxpdf_config_file()
  candidate <- tempfile("dxpdf-python-", tmpdir = directory)
  on.exit(unlink(candidate), add = TRUE)
  writeLines(python, candidate, useBytes = TRUE)
  if (!file.rename(candidate, target)) {
    if (!file.copy(candidate, target, overwrite = TRUE))
      stop("Could not save the verified Python path.", call. = FALSE)
  }
  python
}

#' Prepare Python and dxpdf for Word-to-PDF conversion
#'
#' Uses reticulate and uv in a separate R process to download a compatible
#' Python and a tested dxpdf version into a managed environment. This operation
#' requires internet access on first use. It never installs into the user's
#' system Python or runs automatically during installation of the R package.
#'
#' @param timeout Maximum number of seconds allowed for the installation.
#' @return The absolute path of the verified Python interpreter, invisibly.
#' @export
setup_dxpdf <- function(timeout = 600) {
  if (!is.numeric(timeout) || length(timeout) != 1L || is.na(timeout) ||
      !is.finite(timeout) || timeout <= 0 || timeout > 3600) {
    stop("timeout must be between 0 and 3600 seconds.", call. = FALSE)
  }
  task <- .start_dxpdf_setup()
  on.exit({
    if (task$process$is_alive()) task$process$kill()
    unlink(task$temp_dir, recursive = TRUE, force = TRUE)
  }, add = TRUE)
  task$process$wait(timeout = as.integer(timeout * 1000))
  if (task$process$is_alive()) {
    stop("Python/dxpdf setup timed out; retry with a longer timeout.",
         call. = FALSE)
  }
  invisible(.finish_dxpdf_setup(task))
}
