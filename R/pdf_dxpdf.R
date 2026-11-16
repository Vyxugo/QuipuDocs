# Motor PDF local basado en dxpdf.
# Python solo se utiliza para convertir DOCX a PDF.

.ch_dxpdf_python <- function() {
  if (.Platform$OS.type == "windows") {
    py <- unname(Sys.which("py"))
    if (nzchar(py)) {
      return(list(comando = py, prefijo = "-3"))
    }
  }

  for (nombre in c("python3", "python")) {
    py <- unname(Sys.which(nombre))
    if (nzchar(py)) {
      return(list(comando = py, prefijo = character()))
    }
  }

  NULL
}

# Comprobar que Python puede importar dxpdf.
.ch_dxpdf_disponible <- function() {
  py <- .ch_dxpdf_python()
  if (is.null(py)) return(FALSE)

  resultado <- tryCatch(
    processx::run(
      command = py$comando,
      args = c(py$prefijo, "-c", "import dxpdf"),
      timeout = 6,
      cleanup_tree = TRUE,
      windows_hide_window = TRUE,
      error_on_status = FALSE
    ),
    error = identity
  )

  !inherits(resultado, "error") &&
    isTRUE(resultado$status == 0L)
}

# Convertir archivos DOCX sin usar Microsoft Word.
.ch_dxpdf_convertir <- function(archivos, dir_salida,
                                timeout_segundos = 15) {
  py <- .ch_dxpdf_python()

  if (is.null(py)) {
    stop("Python no está disponible.", call. = FALSE)
  }

  if (!is.numeric(timeout_segundos) ||
      length(timeout_segundos) != 1L ||
      !is.finite(timeout_segundos) ||
      timeout_segundos <= 0) {
    stop("El tiempo límite de dxpdf no es válido.")
  }

  dir.create(dir_salida, recursive = TRUE,
             showWarnings = FALSE)

  dir_salida <- normalizePath(
    dir_salida, winslash = "/", mustWork = TRUE
  )

  script_python <- paste(
    "import sys; import dxpdf;",
    "dxpdf.convert_file(sys.argv[1], sys.argv[2])"
  )

  salidas <- character()
  errores <- character()

  for (archivo in archivos) {
    entrada <- normalizePath(
      archivo, winslash = "/", mustWork = TRUE
    )

    nombre <- paste0(
      tools::file_path_sans_ext(basename(entrada)),
      ".pdf"
    )

    salida <- file.path(dir_salida, nombre)

    # Evitar confundir un PDF anterior con uno nuevo.
    if (file.exists(salida)) unlink(salida)

    resultado <- tryCatch(
      processx::run(
        command = py$comando,
        args = c(
          py$prefijo, "-c", script_python,
          entrada, salida
        ),
        timeout = timeout_segundos,
        cleanup_tree = TRUE,
        windows_hide_window = TRUE,
        error_on_status = FALSE
      ),
      error = identity
    )

    correcto <- !inherits(resultado, "error") &&
      isTRUE(resultado$status == 0L) &&
      file.exists(salida)

    if (correcto) {
      tamano <- file.info(salida)$size
      correcto <- is.finite(tamano) && tamano > 5L
    }

    # Verificar la cabecera PDF.
    if (correcto) {
      cabecera <- tryCatch(
        readBin(salida, what = "raw", n = 5L),
        error = function(e) raw()
      )
      correcto <- identical(
        cabecera, charToRaw("%PDF-")
      )
    }

    if (correcto) {
      salidas <- c(salidas, salida)
    } else {
      detalle <- if (inherits(resultado, "error")) {
        conditionMessage(resultado)
      } else {
        paste(
          "Estado:", resultado$status,
          resultado$stderr, resultado$stdout
        )
      }

      errores <- c(
        errores, paste(basename(entrada), detalle)
      )
      if (file.exists(salida)) unlink(salida)
    }
  }

  list(salidas = salidas, log = errores)
}
