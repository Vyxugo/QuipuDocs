.tipo_plantilla <- function(plantilla) {
  ext <- tolower(tools::file_ext(plantilla))
  if (ext == "docx") "word"
  else if (ext %in% c("png", "jpg", "jpeg")) "imagen"
  else stop("The template must be a .docx (Word) or a .png/.jpg image", call. = FALSE)
}

generar_lote <- function(datos, plantilla, dir_salida = "salida", formatos = NULL,
                         patron_nombre = NULL, elementos = NULL, progreso = NULL,
                         comprimir = FALSE, qr_tam_cm = 3) {
  tipo <- .tipo_plantilla(plantilla)
  if (!file.exists(plantilla)) stop("Template not found: ", plantilla, call. = FALSE)
  if (!nrow(datos)) stop("The table has no rows.", call. = FALSE)
  permitidos <- if (tipo == "word") c("docx", "pdf") else c("png", "pdf")
  formatos <- formatos %||% permitidos
  if (!all(formatos %in% permitidos)) stop("Formats allowed for this template: ", paste(permitidos, collapse = ", "), call. = FALSE)
  if (!length(formatos)) stop("Choose at least one format.", call. = FALSE)
  if (tipo == "imagen" && !length(elementos)) stop("The text design (elements) is missing.", call. = FALSE)

  campos <- if (tipo == "word") campos_plantilla(plantilla) else unique(unlist(lapply(elementos, function(e) campos_en_texto(e$texto))))
  chk <- validar_datos(datos, campos)
  avisos <- character()
  if (!chk$ok) avisos <- c(avisos, paste0("Fields without a column in the table (they will be empty): ", paste(chk$faltan, collapse = ", ")))
  if ("pdf" %in% formatos && tipo == "word" && !nzchar(buscar_soffice())) {
    stop("To create PDF from Word you need LibreOffice (free: libreoffice.org). ",
         "Elige solo 'docx' o instala LibreOffice.", call. = FALSE)
  }

  cn <- normalizar_nombre(names(datos))
  if (is.null(patron_nombre)) {
    if (any(c("archivo", "nombre_archivo") %in% cn)) {
      patron_nombre <- paste0("{{", intersect(c("archivo", "nombre_archivo"), cn)[1], "}}")
    } else {
      base <- intersect(c("nombre", "participante", "destinatario"), cn)
      patron_nombre <- paste0("{{n}}_{{", (if (length(base)) base[1] else cn[1]), "}}")
    }
  }
  n <- nrow(datos)
  nombres <- vapply(seq_len(n), function(i) limpiar_archivo(rellenar_texto(patron_nombre, valores_fila(datos, i))), character(1))
  nombres <- nombres_unicos(nombres)

  dir.create(dir_salida, showWarnings = FALSE, recursive = TRUE)
  d_word <- file.path(dir_salida, "Word"); d_pdf <- file.path(dir_salida, "PDF"); d_png <- file.path(dir_salida, "Imagen")
  tmp_docx <- NULL
  if (tipo == "word") {
    if ("docx" %in% formatos) { dir.create(d_word, showWarnings = FALSE); tmp_docx <- d_word }
    else { tmp_docx <- tempfile("chasqui_docx_"); dir.create(tmp_docx); on.exit(unlink(tmp_docx, recursive = TRUE), add = TRUE) }
  }
  if ("pdf" %in% formatos) dir.create(d_pdf, showWarnings = FALSE)
  if (tipo == "imagen" && "png" %in% formatos) dir.create(d_png, showWarnings = FALSE)

  archivos <- character(); errores <- data.frame(fila = integer(), mensaje = character(), stringsAsFactors = FALSE)
  docx_ok <- character()
  for (i in seq_len(n)) {
    v <- valores_fila(datos, i)
    r <- tryCatch({
      if (tipo == "word") {
        f <- file.path(tmp_docx, paste0(nombres[i], ".docx"))
        rellenar_docx(plantilla, v, f, qr_tam_cm = qr_tam_cm)
        docx_ok <- c(docx_ok, f)
        if ("docx" %in% formatos) archivos <- c(archivos, f)
      } else {
        img <- renderizar_imagen(plantilla, elementos, v)
        if ("png" %in% formatos) {
          f <- file.path(d_png, paste0(nombres[i], ".png")); magick::image_write(img, f, format = "png"); archivos <- c(archivos, f)
        }
        if ("pdf" %in% formatos) {
          f <- file.path(d_pdf, paste0(nombres[i], ".pdf")); imagen_a_pdf(img, f); archivos <- c(archivos, f)
        }
      }
      NULL
    }, error = function(e) conditionMessage(e))
    if (!is.null(r)) errores[nrow(errores) + 1, ] <- list(i, r)
    if (is.function(progreso)) progreso(i, n)
  }

  if (tipo == "word" && "pdf" %in% formatos && length(docx_ok)) {
    pdfs <- tryCatch(docx_a_pdf(docx_ok, d_pdf), error = function(e) { avisos <<- c(avisos, conditionMessage(e)); character() },
                     warning = function(w) { avisos <<- c(avisos, conditionMessage(w)); character() })
    archivos <- c(archivos, pdfs)
  }

  zipf <- NULL
  if (isTRUE(comprimir) && length(archivos)) {
    zipf <- paste0(normalizePath(dir_salida), ".zip")
    if (file.exists(zipf)) file.remove(zipf)
    rel <- list.files(dir_salida, recursive = TRUE)
    zip::zip(zipf, files = rel, root = normalizePath(dir_salida), mode = "mirror")
  }
  list(archivos = archivos, errores = errores, avisos = avisos, dir = dir_salida, zip = zipf)
}

generar_uno <- function(plantilla, valores, dir_salida = tempfile("chasqui_uno_"), ...) {
  d <- as.data.frame(lapply(as.list(valores), as.character), stringsAsFactors = FALSE, check.names = FALSE)
  generar_lote(d, plantilla, dir_salida, ...)
}
