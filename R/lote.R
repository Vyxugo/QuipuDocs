#' Generate one document per table row
#'
#' Creates one Word or image document per row, in the formats requested.
#'
#' @param datos data.frame (see `leer_datos()`), one row per document.
#' @param plantilla Path to a .docx with fields `{{...}}`, or to a PNG/JPG.
#' @param dir_salida Output folder.
#' @param formatos Word: "docx" and/or "pdf". Image: "png" and/or "pdf".
#' @param patron_nombre File name pattern, e.g. `"{{n}}_{{nombre}}"`.
#' @param elementos Certificate design (Text, QR and Image; see `diseno_imagen()`).
#' @param progreso Optional `function(i, n)` to report progress.
#' @param comprimir If `TRUE`, also creates a .zip.
#' @param qr_tam_cm Side of QR codes in Word templates, in cm.
#' @param qr_fondo QR background: `"white"` or `"transparent"`.
#' @param qr_color QR module color, e.g. `"#000000"`.
#' @param qr_borde QR shape border: `"match"`, `"template"`, or `"none"`.
#' @param render_as Optional named field types: `"text"`, `"qr"` or
#'   `"image"`. Image values are resolved only when documents are generated.
#' @param image_fit Default fitting inside Word shapes: `"fit"` or `"fill"`.
#' @param image_width_cm Default inline image width (cm), overridable per field.
#' @param image_height_cm Optional maximum inline height (cm); default `NULL`.
#' @param image_options Per-field shape `fit` or inline `width_cm` options.
#' @param image_cache_dir Optional private cache for reuse across documents.
#' @param allow_local_images Whether local file paths are accepted. Shiny passes `FALSE`.
#' @param indices Optional source row numbers (useful when generating only a
#'   selected row, keeping `{{n}}` equal to its original position).
#' @return List with `archivos`, `errores`, `avisos`, `dir` and `zip`.
#'
#' @name generar_lote
#' @usage generar_lote(datos, plantilla, dir_salida = "salida",
#'   formatos = NULL, patron_nombre = NULL, elementos = NULL, progreso = NULL,
#'   comprimir = FALSE, qr_tam_cm = 3, indices = NULL, qr_fondo = "white",
#'   qr_color = "#000000", qr_borde = "match", render_as = NULL,
#'   image_fit = "fit", image_width_cm = 5, image_height_cm = NULL,
#'   image_options = NULL, image_cache_dir = NULL,
#'   allow_local_images = TRUE)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' plantilla <- list.files(chasqui_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#' datos <- data.frame(nombre = c("Ana", "Luis"), cargo = c("Gerente", "Jefe"))
#'
#' generar_lote(datos, plantilla, dir_salida = tempfile(), formatos = "docx")
NULL

#' Generate a single document from a form
#'
#' Builds a one-row table from `valores` and calls `generar_lote()`.
#'
#' @param plantilla Path to a .docx or an image.
#' @param valores Named list: `list(nombre = "Ana", cargo = "Gerente")`.
#' @param dir_salida Output folder.
#' @param ... Further arguments passed to `generar_lote()` (formatos, elementos,
#'   ...).
#' @return The result of `generar_lote()`.
#'
#' @name generar_uno
#' @usage generar_uno(plantilla, valores,
#'   dir_salida = tempfile("chasqui_uno_"), ...)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' plantilla <- list.files(chasqui_ejemplos(), pattern = "docx$", full.names = TRUE)[1]
#'
#' generar_uno(plantilla, list(nombre = "Ana", cargo = "Gerente"), formatos = "docx")
NULL

.tipo_plantilla <- function(plantilla) {
  ext <- tolower(tools::file_ext(plantilla))
  if (ext == "docx") "word"
  else if (ext %in% c("png", "jpg", "jpeg")) "imagen"
  else stop("The template must be a .docx (Word) or a .png/.jpg image", call. = FALSE)
}

generar_lote <- function(datos, plantilla, dir_salida = "salida", formatos = NULL,
                         patron_nombre = NULL, elementos = NULL, progreso = NULL,
                         comprimir = FALSE, qr_tam_cm = 3, indices = NULL,
                         qr_fondo = "white", qr_color = "#000000",
                         qr_borde = "match", render_as = NULL,
                         image_fit = "fit", image_width_cm = 5,
                         image_height_cm = NULL, image_options = NULL,
                         image_cache_dir = NULL, allow_local_images = TRUE) {
  qr_fondo <- match.arg(qr_fondo, c("white", "transparent"))
  qr_borde <- match.arg(qr_borde, c("match", "template", "none"))
  tipo <- .tipo_plantilla(plantilla)
  if (!file.exists(plantilla)) stop("Template not found: ", plantilla, call. = FALSE)
  if (!nrow(datos)) stop("The table has no rows.", call. = FALSE)
  .comprobar_columnas(datos)
  if (is.null(indices)) indices <- seq_len(nrow(datos))
  if (!is.numeric(indices) || length(indices) != nrow(datos) ||
      anyNA(indices) || any(!is.finite(indices)) ||
      any(indices < 1 | indices != floor(indices))) {
    stop("'indices' debe contener un n\u00famero de fila positivo por documento.", call. = FALSE)
  }
  permitidos <- if (tipo == "word") c("docx", "pdf") else c("png", "pdf")
  # Creating DOCX must not require the optional LibreOffice installation.
  formatos <- formatos %||% if (tipo == "word") "docx" else permitidos
  if (!all(formatos %in% permitidos)) stop("Formats allowed for this template: ", paste(permitidos, collapse = ", "), call. = FALSE)
  if (!length(formatos)) stop("Choose at least one format.", call. = FALSE)
  if (tipo == "imagen" && !length(elementos)) stop("The text design (elements) is missing.", call. = FALSE)

  campos <- if (tipo == "word") campos_plantilla(plantilla) else unique(unlist(lapply(elementos, function(e) campos_en_texto(e$texto))))
  # The public batch API also accepts a raw table read by leer_datos().
  # With no explicit mapping, match embedded-cell references by field name.
  # Shiny/mapear_datos() already supplies these references and takes priority.
  if (tipo == "imagen" && is.null(attr(datos, "chasqui_image_refs"))) {
    emb <- attr(datos, "chasqui_embedded_images")
    if (is.data.frame(emb) && nrow(emb)) {
      fotos <- unique(unlist(lapply(elementos, function(el)
        if (identical(el$tipo, "imagen")) campos_en_texto(el$texto) else character())))
      posibles <- match(fotos, normalizar_nombre(names(datos)))
      referencias <- lapply(which(!is.na(posibles)), function(j) {
        subset <- emb[emb$column == posibles[[j]] & emb$status == "available" &
          !is.na(emb$data_row), , drop = FALSE]
        if (!nrow(subset)) return(subset)
        subset$field <- fotos[[j]]
        subset
      })
      referencias <- Filter(function(x) nrow(x) > 0L, referencias)
      if (length(referencias)) attr(datos, "chasqui_image_refs") <- do.call(rbind, referencias)
    }
  }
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
  valores_indice <- function(i) {
    v <- valores_fila(datos, i)
    v$n <- as.character(indices[i])
    v
  }
  nombres <- vapply(seq_len(n), function(i) {
    limpiar_archivo(rellenar_texto(patron_nombre, valores_indice(i)))
  }, character(1))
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

  requiere_imagenes <- if (tipo == "word") any(.tipos_render_campos(campos, render_as) == "image") else
    any(vapply(elementos, function(e) identical(e$tipo, "imagen"), logical(1)))
  if (requiere_imagenes) {
    if (is.null(image_cache_dir)) {
      image_cache_dir <- crear_cache_imagenes()
      on.exit(limpiar_cache_imagenes(image_cache_dir), add = TRUE)
    } else .comprobar_cache_imagenes(image_cache_dir)
  }
  archivos <- character(); errores <- data.frame(fila = integer(), mensaje = character(), stringsAsFactors = FALSE)
  docx_ok <- character()
  filas_docx <- integer()
  for (i in seq_len(n)) {
    v <- valores_indice(i)
    r <- tryCatch({
      if (tipo == "word") {
        f <- file.path(tmp_docx, paste0(nombres[i], ".docx"))
        rellenar_docx(plantilla, v, f, qr_tam_cm = qr_tam_cm,
                      qr_fondo = qr_fondo, qr_color = qr_color,
                      qr_borde = qr_borde, render_as = render_as,
                      image_fit = image_fit,
                      image_width_cm = image_width_cm,
                      image_height_cm = image_height_cm,
                      image_options = image_options,
                      image_cache_dir = image_cache_dir,
                      allow_local_images = allow_local_images)
        docx_ok <- c(docx_ok, f)
        filas_docx <- c(filas_docx, indices[i])
        if ("docx" %in% formatos) archivos <- c(archivos, f)
      } else {
        img <- renderizar_imagen(plantilla, elementos, v,
          image_cache_dir = image_cache_dir, allow_local_images = allow_local_images)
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
    # A partially failed conversion must never be reported as a successful lot.
    esperados <- file.path(d_pdf, paste0(tools::file_path_sans_ext(basename(docx_ok)), ".pdf"))
    for (j in seq_along(esperados)) {
      if (!file.exists(esperados[j])) {
        errores[nrow(errores) + 1L, ] <- list(
          filas_docx[j], paste0("PDF conversion failed: ", basename(docx_ok[j])))
      }
    }
  }

  zipf <- NULL
  if (isTRUE(comprimir) && length(archivos)) {
    zipf <- paste0(normalizePath(dir_salida), ".zip")
    if (file.exists(zipf)) file.remove(zipf)
    raiz <- normalizePath(dir_salida, winslash = "/", mustWork = TRUE)
    producidos <- normalizePath(archivos[file.exists(archivos)],
                                winslash = "/", mustWork = TRUE)
    prefijo <- paste0(raiz, "/")
    if (any(!startsWith(producidos, prefijo))) {
      stop("Hay archivos generados fuera de la carpeta de salida.", call. = FALSE)
    }
    relativos <- substring(producidos, nchar(prefijo) + 1L)
    zip::zip(zipf, files = relativos, root = raiz, mode = "mirror")
  }
  list(archivos = archivos, errores = errores, avisos = avisos, dir = dir_salida, zip = zipf)
}

generar_uno <- function(plantilla, valores, dir_salida = tempfile("chasqui_uno_"), ...) {
  ref <- attr(valores, "chasqui_image_refs")
  d <- as.data.frame(lapply(as.list(valores), as.character), stringsAsFactors = FALSE, check.names = FALSE)
  if (is.list(ref) && length(ref)) {
    registros <- lapply(names(ref), function(campo)
      data.frame(field = campo, media_part = ref[[campo]]$media_part,
                 data_row = 1L, stringsAsFactors = FALSE))
    attr(d, "chasqui_image_refs") <- do.call(rbind, registros)
    attr(d, "chasqui_excel_file") <- ref[[1L]]$xlsx_file
  }
  generar_lote(d, plantilla, dir_salida, ...)
}
