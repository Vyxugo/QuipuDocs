# Browser editor bridge for image certificates. Only produces small, session-
# scoped data URIs; this is NOT the raster/PDF export engine.
.studio_data_png <- function(img) {
  paste0("data:image/png;base64,",
    jsonlite::base64_enc(magick::image_write(img, format = "png")))
}

.studio_background <- function(path, max_width = 1500L) {
  img <- magick::image_read(path)
  if (length(img) > 1L) img <- img[1L]
  info <- magick::image_info(img)
  if (info$width > max_width) img <- magick::image_scale(img, as.character(max_width))
  sz <- magick::image_info(img)
  list(src = .studio_data_png(img), width = sz$width, height = sz$height)
}

.studio_texto <- function(el, valores, unassigned = character()) {
  v <- valores
  fields <- campos_en_texto(el$texto)
  for (field in fields) {
    x <- v[[field]]
    if (field %in% unassigned &&
        (is.null(x) || length(x) != 1L || is.na(x) ||
         !nzchar(trimws(as.character(x)))))
      v[[field]] <- paste0("{{", field, "}}")
  }
  rellenar_texto(el$texto, v)
}

.studio_objeto <- function(el, valores, canvas_width = 1100L,
                           canvas_height = 750L, cache_dir = NULL,
                           unassigned = character()) {
  tipo <- el$tipo %||% "texto"
  txt <- .studio_texto(el, valores, unassigned)
  asset <- NULL
  err <- NULL
  if (identical(tipo, "qr") && nzchar(trimws(txt)) &&
      !grepl("^\\{\\{[^{}]+\\}\\}$", txt)) {
    asset <- tryCatch({
      lado <- max(24, round((el$tam %||% 100) * canvas_width / 1000))
      qr <- generar_qr(txt, tam = lado, color = el$color %||% "#000000",
        fondo = if (identical(el$qr_fondo %||% "white", "transparent"))
          "#FFFFFF00" else "#FFFFFF")
      .studio_data_png(qr)
    }, error = function(e) {
      err <<- "QR unavailable: check the value and QR color."
      NULL
    })
  }
  if (identical(tipo, "qr") && is.null(asset) && is.null(err)) {
    err <- if (!nzchar(trimws(txt))) "QR: source is empty in this row."
      else "QR: select a data source or enter a value."
  }
  if (identical(tipo, "imagen")) {
    asset <- tryCatch({
      fields <- campos_en_texto(el$texto)
      if (length(fields) > 1L || (length(fields) == 1L &&
          !identical(trimws(el$texto), paste0("{{", fields[[1L]], "}}"))))
        stop("Image expects one field")
      references <- attr(valores, "chasqui_image_refs")
      reference <- if (length(fields) == 1L && is.list(references))
        references[[fields[[1L]]]] else NULL
      val <- if (length(fields) == 1L) valores[[fields[[1L]]]] else txt
      path <- .ruta_imagen_word(val, reference, cache_dir,
        allow_local_images = FALSE)
      .validar_imagen_word(path)
      w <- max(2L, as.integer(round(canvas_width * (el$image_width %||% 20) / 100)))
      h <- max(2L, as.integer(round(canvas_height * (el$image_height %||% 25) / 100)))
      if (w > canvas_width || h > canvas_height) stop("Invalid image dimensions")
      .studio_data_png(.imagen_certificado(path, w, h, el$image_fit %||% "fit"))
    }, error = function(e) {
      # Do not expose full URLs, credentials or paths in browser messages.
      reason <- conditionMessage(e)
      err <<- if (grepl("expects one field", reason, fixed = TRUE))
        "Image: select a single source field."
      else if (grepl("Google Drive image unavailable", reason, fixed = TRUE))
        "Google Drive image unavailable: allow 'Anyone with the link' (Viewer) access, or use a direct public HTTPS image URL."
      else "Image unavailable: check the HTTPS URL or Excel cell image."
      NULL
    })
  }
  list(id = el$id, type = tipo, x = as.numeric(el$x), y = as.numeric(el$y),
    size = as.numeric(el$tam), width = as.numeric(el$image_width %||% 20),
    height = as.numeric(el$image_height %||% 25),
    text_width = as.numeric(el$ancho %||% 0),
    text_height = as.numeric(el$alto_texto %||% 0),
    text = if (identical(tipo, "texto")) txt else "",
    editable = identical(tipo, "texto") &&
      is.character(el$texto) && length(el$texto) == 1L &&
      !grepl("\\{\\{|\\}\\}", el$texto),
    src = asset, error = err,
    align = el$alineacion %||% "centro", font = .fuente_im(el$fuente),
    color = el$color %||% "#000000", bold = isTRUE(el$negrita),
    italic = isTRUE(el$cursiva))
}

# Parse only finite canvas geometry, never evaluate client-supplied code.
.studio_geometria <- function(accion, elemento) {
  if (!is.list(accion) || !is.list(elemento)) return(NULL)
  numero <- function(k, minimum, maximum) {
    v <- accion[[k]]
    if (!is.numeric(v) || length(v) != 1L || !is.finite(v)) return(NULL)
    as.numeric(max(minimum, min(maximum, v)))
  }
  if (identical(accion$kind, "move")) {
    x <- numero("x", 0, 100); y <- numero("y", 0, 100)
    if (is.null(x) || is.null(y)) return(NULL)
    return(list(x = round(x * 2) / 2, y = round(y * 2) / 2))
  }
  if (identical(accion$kind, "resize")) {
    # The browser sends a single atomic geometry update, including the box
    # position when a side/corner is pulled. Older clients only send size.
    has_x <- !is.null(accion$x)
    has_y <- !is.null(accion$y)
    if (xor(has_x, has_y)) return(NULL)
    coords <- list()
    if (has_x) {
      x <- numero("x", 0, 100); y <- numero("y", 0, 100)
      if (is.null(x) || is.null(y)) return(NULL)
      coords <- list(x = round(x * 2) / 2, y = round(y * 2) / 2)
    }
    if (identical(elemento$tipo, "imagen")) {
      w <- numero("width", 1, 100); h <- numero("height", 1, 100)
      if (is.null(w) || is.null(h)) return(NULL)
      return(c(list(image_width = round(w), image_height = round(h)), coords))
    }
    if (identical(elemento$tipo, "texto") && !is.null(accion$text_width)) {
      w <- numero("text_width", 1, 100)
      h <- numero("text_height", 0, 100)
      if (is.null(w) || is.null(h)) return(NULL)
      return(c(list(ancho = round(w * 2) / 2,
                    alto_texto = round(h * 2) / 2), coords))
    }
    size <- numero("size", 6, 400)
    if (is.null(size)) return(NULL)
    return(c(list(tam = round(size)), coords))
  }
  NULL
}

# Text formatting and inline text editing are certificate-only operations.
# Validate every browser payload before changing an element or its JSON state.
.studio_formato_seguro <- function(elemento, campo, valor) {
  if (!is.list(elemento) || !identical(elemento$tipo, "texto") ||
      !is.character(campo) || length(campo) != 1L) return(NULL)
  if (identical(campo, "tam")) {
    if (!is.numeric(valor) || length(valor) != 1L || !is.finite(valor) ||
        valor < 6 || valor > 400) return(NULL)
    return(list(tam = as.numeric(round(valor))))
  }
  if (identical(campo, "fuente")) {
    fuentes <- c("serif", "sans", "mono", "Arial", "Calibri", "Georgia",
                 "Times New Roman", "Verdana", "DejaVu Sans")
    if (!is.character(valor) || length(valor) != 1L ||
        is.na(valor) || !valor %in% fuentes) return(NULL)
    return(list(fuente = valor))
  }
  if (identical(campo, "alineacion")) {
    if (!is.character(valor) || length(valor) != 1L ||
        is.na(valor) || !valor %in% c("izquierda", "centro", "derecha", "justificado")) return(NULL)
    return(list(alineacion = valor))
  }
  if (campo %in% c("negrita", "cursiva")) {
    if (!is.logical(valor) || length(valor) != 1L || is.na(valor)) return(NULL)
    return(stats::setNames(list(valor), campo))
  }
  if (identical(campo, "color")) {
    if (!is.character(valor) || length(valor) != 1L ||
        is.na(valor) || !grepl("^#[[:xdigit:]]{6}$", valor)) return(NULL)
    return(list(color = valor))
  }
  NULL
}

.studio_texto_directo <- function(elemento, texto) {
  if (!is.list(elemento) || !identical(elemento$tipo, "texto") ||
      !is.character(elemento$texto) || length(elemento$texto) != 1L ||
      grepl("\\{\\{|\\}\\}", elemento$texto) ||
      !is.character(texto) || length(texto) != 1L || is.na(texto) ||
      nchar(texto, type = "chars") > 5000L ||
      grepl("\\{\\{|\\}\\}", texto)) return(NULL)
  gsub("\r\n?", "\n", texto, perl = TRUE)
}
