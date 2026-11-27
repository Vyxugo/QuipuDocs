# Local DOCX-to-PDF conversion through a Python dxpdf installation.

.find_dxpdf_python <- function() {
  # Prefer Quipu's previously verified interpreter when it is still present.
  managed <- .dxpdf_managed_python()
  if (nzchar(managed)) {
    return(list(command = managed, prefix = character()))
  }

  if (.Platform$OS.type == "windows") {
    py <- unname(Sys.which("py"))
    if (nzchar(py)) {
      return(list(command = py, prefix = "-3"))
    }
  }

  for (name in c("python3", "python")) {
    py <- unname(Sys.which(name))
    if (nzchar(py)) {
      return(list(command = py, prefix = character()))
    }
  }

  NULL
}

# Check whether the configured Python interpreter can import dxpdf.
.is_dxpdf_available <- function() {
  py <- .find_dxpdf_python()
  if (is.null(py)) return(FALSE)

  result <- tryCatch(
    processx::run(
      command = py$command,
      args = c(py$prefix, "-c", "import dxpdf"),
      timeout = 6000,
      cleanup_tree = TRUE,
      windows_hide_window = TRUE,
      error_on_status = FALSE
    ),
    error = identity
  )

  !inherits(result, "error") &&
    isTRUE(result$status == 0L)
}

# Convert DOCX files.
.convert_docx_with_dxpdf <- function(files, output_dir,
                                timeout_seconds = 15) {
  py <- .find_dxpdf_python()

  if (is.null(py)) {
    abort_quipu("errors.pdf_python_missing")
  }

  if (!is.numeric(timeout_seconds) ||
      length(timeout_seconds) != 1L ||
      !is.finite(timeout_seconds) ||
      timeout_seconds <= 0) {
    abort_quipu("errors.pdf_timeout_invalid")
  }

  dir.create(output_dir, recursive = TRUE,
             showWarnings = FALSE)

  output_dir <- normalizePath(
    output_dir, winslash = "/", mustWork = TRUE
  )

  python_script <- paste(
    "import sys; import dxpdf;",
    "dxpdf.convert_file(sys.argv[1], sys.argv[2])"
  )

  outputs <- character()
  errors <- character()

  for (file in files) {
    input <- normalizePath(
      file, winslash = "/", mustWork = TRUE
    )

    name <- paste0(
      tools::file_path_sans_ext(basename(input)),
      ".pdf"
    )

    output <- file.path(output_dir, name)

    # Remove stale PDF outputs before conversion.
    if (file.exists(output)) unlink(output)

    result <- tryCatch(
      processx::run(
        command = py$command,
        args = c(
          py$prefix, "-c", python_script,
          input, output
        ),
        timeout = 1000 * timeout_seconds,
        cleanup_tree = TRUE,
        windows_hide_window = TRUE,
        error_on_status = FALSE
      ),
      error = identity
    )

    valid <- !inherits(result, "error") &&
      isTRUE(result$status == 0L) &&
      file.exists(output)

    if (valid) {
      size <- file.info(output)$size
      valid <- is.finite(size) && size > 5L
    }

    # Verify the PDF file signature.
    if (valid) {
      header <- tryCatch(
        readBin(output, what = "raw", n = 5L),
        error = function(e) raw()
      )
      valid <- identical(
        header, charToRaw("%PDF-")
      )
    }

    if (valid) {
      outputs <- c(outputs, output)
    } else {
      detail <- if (inherits(result, "error")) {
        conditionMessage(result)
      } else {
        paste(
          "Status:", result$status,
          result$stderr, result$stdout
        )
      }

      errors <- c(
        errors, paste(basename(input), detail)
      )
      if (file.exists(output)) unlink(output)
    }
  }

  list(outputs = outputs, log = errors)
}
