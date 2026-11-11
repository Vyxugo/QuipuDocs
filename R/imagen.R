#' Create a design element for an image template
#'
#' Positions are percentages of the image (0-100) and mark the element center.
#' Text can contain fields, e.g. `"Se otorga a {{participante}}"`.
#'
#' @param texto Fixed text and/or text with fields `{{...}}`.
#' @param x,y Position in percent.
#' @param tam Size, relative to a 1000 px wide image (40 = large, 20 = normal).
#' @param color Hexadecimal color.
#' @param alineacion "centro", "izquierda", "derecha" or "justificado".
#' @param fuente "serif", "sans", "mono" or an installed font name.
#' @param negrita,cursiva `TRUE` or `FALSE`.
#' @param ancho Maximum block width in percent (0 = no wrapping).
#' @param alto_texto Minimum height of a Text box in percent of the background
#'   height (0 = automatic). Only controls the editor frame; text remains
#'   vertically centered, so resizing the frame does not distort the font.
#' @param tipo `"texto"` (default), `"qr"`, or `"imagen"`.
#' @param image_width,image_height Width and height of an Image box as a
#'   percentage of the background's width and height respectively.
#' @param image_fit `"fit"` shows the complete picture; `"fill"` crops to the
#'   box. Both preserve aspect ratio.
#' @param qr_fondo QR background, `"white"` (legacy default) or `"transparent"`.
#' @param id Stable identifier for editing this element. Automatically generated
#'   if omitted. It is independent of the element's position in a list.
#' @return List describing the element.
#'
#' @name diseno_imagen
#' @usage diseno_imagen(texto, x = 50, y = 50, tam = 24, color = "#000000",
#'   alineacion = c("centro", "izquierda", "derecha", "justificado"), fuente = "serif",
#'   negrita = FALSE, cursiva = FALSE, ancho = 0, tipo = c("texto", "qr", "imagen"),
#'   image_width = 20, image_height = 25, image_fit = c("fit", "fill"),
#'   qr_fondo = c("white", "transparent"), id = NULL,
#'   alto_texto = 0)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' diseno_imagen("Se otorga a {{participante}}", x = 50, y = 40, tam = 30)
NULL

#' Save a design to a .json file
#'
#' Writes the list of elements, together with the background image name, to a
#' .json file.
#'
#' @param elementos List of elements created with `diseno_imagen()`.
#' @param archivo Path of the .json file.
#' @param imagen Name of the background image (informative only).
#' @return The path `archivo`, invisibly.
#'
#' @name guardar_diseno
#' @usage guardar_diseno(elementos, archivo, imagen = "")
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' elementos <- list(diseno_imagen("Se otorga a {{participante}}", y = 40))
#'
#' guardar_diseno(elementos, tempfile(fileext = ".json"))
NULL

#' Read a saved design
#'
#' Reads a .json file written by `guardar_diseno()` and rebuilds each element
#' with `diseno_imagen()`.
#'
#' @param archivo Path of the .json file.
#' @return List of elements.
#'
#' @name leer_diseno
#' @usage leer_diseno(archivo)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' elementos <- list(diseno_imagen("Se otorga a {{participante}}", y = 40))
#' archivo <- tempfile(fileext = ".json")
#' guardar_diseno(elementos, archivo)
#'
#' leer_diseno(archivo)
NULL

#' Font name for magick
#'
#' magick uses font FAMILY names ("Times New Roman", "DejaVu Serif"), not
#' hyphenated names.
#'
#' @name .fuente_im
#' @noRd
NULL

#' Draw a design on the background image
#'
#' Draws text, QR codes or images on top of the background, replacing the
#' fields `{{...}}` with `valores`.
#'
#' @param fondo Path to the background image (PNG or JPG).
#' @param elementos List of elements (see `diseno_imagen()`).
#' @param valores Named list with the data of one row.
#' @param ancho_salida If given, shrinks the image to this width in pixels
#'   (preview).
#' @param image_cache_dir Optional private image cache shared across rows.
#' @param allow_local_images Allow local file paths (off in the Shiny app).
#' @param preview If `TRUE`, show non-exported editing placeholders for
#'   unassigned image/QR elements instead of producing false content.
#' @return A `magick-image` object.
#'
#' @name renderizar_imagen
#' @usage renderizar_imagen(fondo, elementos, valores = list(),
#'   ancho_salida = NULL, image_cache_dir = NULL,
#'   allow_local_images = TRUE, preview = FALSE)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' fondo <- tempfile(fileext = ".png")
#' magick::image_write(magick::image_blank(1000, 700, "white"), fondo)
#' elementos <- list(diseno_imagen("Se otorga a {{participante}}", y = 40))
#'
#' renderizar_imagen(fondo, elementos, list(participante = "Ana"))
NULL

#' Save a magick image as a one-page PDF
#'
#' Does not need Ghostscript. Produces an exact A4 page with the
#' image centered and scaled proportionally (no stretching).
#'
#' @param img A `magick-image` object.
#' @param archivo Path of the PDF.
#' @return The path `archivo`, invisibly.
#'
#' @name imagen_a_pdf
#' @usage imagen_a_pdf(img, archivo)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' fondo <- tempfile(fileext = ".png")
#' magick::image_write(magick::image_blank(1000, 700, "white"), fondo)
#' elementos <- list(diseno_imagen("Se otorga a {{participante}}", y = 40))
#' img <- renderizar_imagen(fondo, elementos, list(participante = "Ana"))
#'
#' imagen_a_pdf(img, tempfile(fileext = ".pdf"))
NULL

diseno_imagen <- function(texto, x = 50, y = 50, tam = 24, color = "#000000",
                          alineacion = c("centro", "izquierda", "derecha", "justificado"),
                          fuente = "serif", negrita = FALSE, cursiva = FALSE, ancho = 0,
                          tipo = c("texto", "qr", "imagen"), image_width = 20,
                          image_height = 25, image_fit = c("fit", "fill"),
                          qr_fondo = c("white", "transparent"), id = NULL,
                          alto_texto = 0) {
  tipo <- match.arg(tipo)
  image_fit <- match.arg(image_fit)
  qr_fondo <- match.arg(qr_fondo)
  if (is.null(id)) id <- .nuevo_id_diseno()
  if (!.id_valido_diseno(id))
    stop("Element id must contain only letters, digits, underscores or hyphens.", call. = FALSE)
  if (!is.numeric(alto_texto) || length(alto_texto) != 1L ||
      is.na(alto_texto) || !is.finite(alto_texto) ||
      alto_texto < 0 || alto_texto > 100)
    stop("Text box height must be between 0 and 100 percent.", call. = FALSE)
  if (tipo == "imagen") {
    for (v in list(image_width, image_height)) {
      if (!is.numeric(v) || length(v) != 1L || is.na(v) || !is.finite(v) ||
          v <= 0 || v > 100) stop("Image box dimensions must be between 0 and 100 percent.", call. = FALSE)
    }
  }
  list(texto = texto, x = x, y = y, tam = tam, color = color,
       alineacion = match.arg(alineacion), fuente = fuente,
       negrita = isTRUE(negrita), cursiva = isTRUE(cursiva), ancho = ancho,
       alto_texto = alto_texto,
       tipo = tipo, image_width = image_width, image_height = image_height,
       image_fit = image_fit, qr_fondo = qr_fondo, id = id)
}

# The editor operates on IDs, never positional list indices. Legacy JSON is
# assigned an ID on load, and duplicate IDs from imported JSON are repaired.
# This does not change the meaning, order or appearance of legacy elements.
.nuevo_id_diseno <- function() basename(tempfile(pattern = "el_"))

.id_valido_diseno <- function(id) {
  is.character(id) && length(id) == 1L && !is.na(id) &&
    grepl("^[A-Za-z][A-Za-z0-9_-]{0,79}$", id)
}

# Permissive only when importing a legacy/user-supplied design. Explicit IDs
# passed to diseno_imagen() itself are still validated strictly.
.leer_elemento_diseno <- function(e) {
  if (!is.list(e)) stop("Invalid certificate element in JSON.", call. = FALSE)
  args <- e[intersect(names(e), names(formals(diseno_imagen)))]
  if (!.id_valido_diseno(args$id)) args$id <- NULL
  do.call(diseno_imagen, args)
}

.normalizar_elementos_diseno <- function(elementos) {
  if (!is.list(elementos))
    stop("Certificate elements must be a list.", call. = FALSE)
  utilizados <- character()
  for (i in seq_along(elementos)) {
    e <- elementos[[i]]
    if (!is.list(e)) stop("Each certificate element must be a list.", call. = FALSE)
    id <- e$id
    if (!.id_valido_diseno(id) || id %in% utilizados) {
      repeat {
        id <- .nuevo_id_diseno()
        if (!id %in% utilizados) break
      }
    }
    e$id <- id
    elementos[[i]] <- e
    utilizados <- c(utilizados, id)
  }
  elementos
}

.indice_elemento_diseno <- function(elementos, id) {
  if (!.id_valido_diseno(id)) return(NULL)
  indices <- which(vapply(elementos, function(e) identical(e$id, id), logical(1)))
  if (length(indices) != 1L) return(NULL)
  indices[[1L]]
}

.actualizar_elemento_diseno <- function(elementos, id, cambios) {
  i <- .indice_elemento_diseno(elementos, id)
  if (is.null(i)) stop("Selected element no longer exists.", call. = FALSE)
  permitidos <- setdiff(names(formals(diseno_imagen)), "id")
  if (!is.list(cambios) || !length(cambios) ||
      is.null(names(cambios)) || anyDuplicated(names(cambios)) ||
      any(!names(cambios) %in% permitidos))
    stop("Invalid changes to certificate element.", call. = FALSE)
  e <- utils::modifyList(elementos[[i]], cambios)
  elementos[[i]] <- do.call(diseno_imagen,
    e[intersect(names(e), names(formals(diseno_imagen)))])
  elementos
}

.duplicar_elemento_diseno <- function(elementos, id) {
  i <- .indice_elemento_diseno(elementos, id)
  if (is.null(i)) stop("Selected element no longer exists.", call. = FALSE)
  copia <- elementos[[i]]
  copia$id <- .nuevo_id_diseno()
  copia$x <- min(100, max(0, copia$x + 2))
  copia$y <- min(100, max(0, copia$y + 2))
  # Insert after the source, preserving its neighbors' IDs and the layer order.
  append(elementos, list(copia), after = i)
}

.eliminar_elemento_diseno <- function(elementos, id) {
  i <- .indice_elemento_diseno(elementos, id)
  if (is.null(i)) stop("Selected element no longer exists.", call. = FALSE)
  elementos[-i]
}

guardar_diseno <- function(elementos, archivo, imagen = "") {
  elementos <- .normalizar_elementos_diseno(elementos)
  jsonlite::write_json(list(imagen = imagen, elementos = elementos), archivo,
                       auto_unbox = TRUE, pretty = TRUE)
  invisible(archivo)
}

leer_diseno <- function(archivo) {
  x <- jsonlite::read_json(archivo, simplifyVector = FALSE)
  els <- x$elementos %||% x
  .normalizar_elementos_diseno(lapply(els, .leer_elemento_diseno))
}

.fuente_im <- function(f) {
  f <- f %||% "serif"
  windows_mac <- .Platform$OS.type == "windows" || identical(Sys.info()[["sysname"]], "Darwin")
  switch(tolower(f),
         serif = if (windows_mac) "Times New Roman" else "DejaVu Serif",
         sans  = if (windows_mac) "Arial" else "DejaVu Sans",
         mono  = if (windows_mac) "Courier New" else "DejaVu Sans Mono",
         f)
}

.off <- function(x, y) sprintf("%s%d%s%d", ifelse(x < 0, "-", "+"), abs(round(x)), ifelse(y < 0, "-", "+"), abs(round(y)))

# Raster elements use the same source resolver as Word (URL/Excel/authorized
# local files), but have their own canvas geometry rather than Word OOXML shapes.
.imagen_certificado <- function(ruta, ancho, alto, modo) {
  original <- magick::image_read(ruta)
  if (length(original) > 1L) original <- original[1L]
  size <- sprintf("%dx%d", ancho, alto)
  resized <- magick::image_resize(original,
    paste0(size, if (identical(modo, "fill")) "^" else ""))
  magick::image_extent(resized, size, gravity = "center", color = "none")
}

# Only for interactive editing: never drawn into exported certificates.
.guia_certificado <- function(img, el, W, H, etiqueta, ancho = 0, alto = 0) {
  ancho <- if (ancho > 0) ancho else max(95, round(W * 0.11))
  alto <- if (alto > 0) alto else max(48, round(H * 0.07))
  capa <- magick::image_blank(ancho, alto, color = "#F1F5F9E0")
  capa <- magick::image_border(capa, "#B4BCC8", "1x1")
  # Keep the guide ASCII and independent of the potentially missing user data.
  capa <- magick::image_annotate(capa, substr(etiqueta, 1L, 24L),
    gravity = "center", size = max(10, min(19, floor(ancho / 12))),
    color = "#475569", font = .fuente_im("sans"))
  magick::image_composite(img, capa, offset = .off(
    el$x / 100 * W - ancho / 2, el$y / 100 * H - alto / 2))
}

# Justification is rasterized by the same magick engine used for PNG/PDF.
# Each non-final line of a paragraph distributes additional space across its
# words; paragraph-final lines remain left aligned. The target is the text
# box, not the whole certificate. Legacy alignments use their original path.
.texto_justificado_imagen <- function(texto, ancho, tam, color, fuente,
                                      negrita = FALSE, cursiva = FALSE) {
  ancho <- max(4L, as.integer(round(ancho)))
  paso <- max(12L, as.integer(ceiling(tam * 1.7)))
  cpl <- max(8L, floor(ancho / (tam * 0.5)))
  parrafos <- strsplit(texto, "\n", fixed = TRUE)[[1L]]
  if (!length(parrafos)) parrafos <- ""
  lineas <- list()
  for (p in parrafos) {
    envueltas <- if (nzchar(p)) strwrap(p, width = cpl) else ""
    if (!length(envueltas)) envueltas <- ""
    for (i in seq_along(envueltas)) {
      lineas[[length(lineas) + 1L]] <- list(
        texto = envueltas[[i]], justificar = i < length(envueltas))
    }
  }
  alto <- as.integer(paso * length(lineas) + max(12, tam / 2))
  lienzo <- magick::image_blank(ancho, alto, color = "none")
  fuente <- .fuente_im(fuente)
  peso <- if (isTRUE(negrita)) 700 else 400
  estilo <- if (isTRUE(cursiva)) "italic" else "normal"
  medidas <- new.env(parent = emptyenv())
  medir <- function(palabra) {
    if (exists(palabra, envir = medidas, inherits = FALSE))
      return(get(palabra, envir = medidas))
    muestra <- magick::image_blank(max(ancho, 100L), paso + 20L, color = "none")
    muestra <- magick::image_annotate(muestra, palabra,
      gravity = "northwest", size = tam, color = color, font = fuente,
      weight = peso, style = estilo)
    w <- magick::image_info(magick::image_trim(muestra))$width[[1L]]
    assign(palabra, as.numeric(w), envir = medidas)
    as.numeric(w)
  }
  for (i in seq_along(lineas)) {
    linea <- lineas[[i]]
    palabras <- strsplit(trimws(linea$texto), "[[:space:]]+", perl = TRUE)[[1L]]
    if (!length(palabras) || !nzchar(palabras[[1L]])) next
    anchos <- vapply(palabras, medir, numeric(1))
    # A normal space is used for paragraph-final lines and narrow boxes.
    espacio <- medir("n") * 0.35
    margen <- ancho - sum(anchos)
    if (isTRUE(linea$justificar) && length(palabras) > 1L &&
        margen > (length(palabras) - 1L) * espacio) {
      espacio <- margen / (length(palabras) - 1L)
    }
    x <- 0
    for (j in seq_along(palabras)) {
      lienzo <- magick::image_annotate(lienzo, palabras[[j]],
        gravity = "northwest", location = .off(x, (i - 1L) * paso),
        size = tam, color = color, font = fuente,
        weight = peso, style = estilo)
      x <- x + anchos[[j]] + espacio
    }
  }
  lienzo
}

renderizar_imagen <- function(fondo, elementos, valores = list(), ancho_salida = NULL,
                             image_cache_dir = NULL, allow_local_images = TRUE,
                             preview = FALSE) {
  img <- magick::image_read(fondo)
  if (!is.null(ancho_salida)) img <- magick::image_scale(img, as.character(ancho_salida))
  info <- magick::image_info(img); W <- info$width; H <- info$height
  referencias <- attr(valores, "chasqui_image_refs")
  # Shiny distinguishes an unassigned Source from a mapped blank cell. When
  # rendering directly through the public API that information is unavailable.
  campos_libres <- attr(valores, "chasqui_preview_unassigned")
  # Avoid creating a cache (and downloading) unless an assigned Image is used.
  cache <- image_cache_dir
  for (el in elementos) {
    tipo <- el$tipo %||% "texto"
    campos_el <- campos_en_texto(el$texto)
    sin_valor <- length(campos_el) && any(vapply(campos_el, function(campo) {
      valor <- valores[[campo]]
      referencia <- if (is.list(referencias)) referencias[[campo]] else NULL
      if (!is.null(referencia)) return(FALSE)
      if (is.list(valor)) return(!identical(valor$status, "ok") ||
        !is.character(valor$local_path) || length(valor$local_path) != 1L)
      is.null(valor) || length(valor) != 1L || is.na(valor) ||
        !nzchar(trimws(as.character(valor)))
    }, logical(1)))
    valores_texto <- valores
    if (identical(tipo, "imagen")) {
      for (campo in campos_el) {
        valor <- valores_texto[[campo]]
        if (is.list(valor) && is.character(valor$local_path) &&
            length(valor$local_path) == 1L)
          valores_texto[[campo]] <- valor$local_path
      }
    }
    if (isTRUE(preview) && identical(tipo, "texto")) {
      for (campo in campos_el) {
        valor <- valores_texto[[campo]]
        if ((is.null(campos_libres) || campo %in% campos_libres) &&
            (is.null(valor) || is.na(valor) || !nzchar(trimws(as.character(valor)))))
          valores_texto[[campo]] <- paste0("{{", campo, "}}")
      }
    }
    txt <- rellenar_texto(el$texto, valores_texto)
    # Excel's in-cell images have no textual cell value. A verified OOXML
    # reference is sufficient to render Image, even when txt is empty.
    tiene_referencia <- identical(tipo, "imagen") && length(campos_el) == 1L &&
      is.list(referencias) && !is.null(referencias[[campos_el[[1L]]]])
    if (tipo %in% c("qr", "imagen") &&
        (isTRUE(sin_valor) || (!isTRUE(tiene_referencia) && !nzchar(trimws(txt))))) {
      if (isTRUE(preview)) {
        ancho <- if (tipo == "imagen") round(W * (el$image_width %||% 20) / 100) else 0
        alto <- if (tipo == "imagen") round(H * (el$image_height %||% 25) / 100) else 0
        img <- .guia_certificado(img, el, W, H,
          if (length(campos_el) &&
              (is.null(campos_libres) || campos_el[[1L]] %in% campos_libres))
            paste0("{{", campos_el[[1L]], "}}")
          else if (tipo == "imagen") "Missing image" else "Missing QR value",
          ancho, alto)
      }
      next
    }
    if (!isTRUE(tiene_referencia) && !nzchar(trimws(txt))) next
    if (identical(tipo, "qr")) {
      lado <- max(24, round((el$tam %||% 100) * W / 1000))
      qr <- tryCatch(generar_qr(txt, tam = lado, color = el$color %||% "#000000",
        fondo = if (identical(el$qr_fondo %||% "white", "transparent"))
          "#FFFFFF00" else "#FFFFFF"), error = function(e) {
          warning("Could not draw image QR: ", conditionMessage(e), call. = FALSE)
          NULL
        })
      if (is.null(qr)) next
      img <- magick::image_composite(img, qr, offset = .off(
        el$x / 100 * W - lado / 2, el$y / 100 * H - lado / 2))
      next
    }
    if (identical(tipo, "imagen")) {
      ancho <- max(1L, round(W * (el$image_width %||% 20) / 100))
      alto <- max(1L, round(H * (el$image_height %||% 25) / 100))
      # Never emit an unbounded or zero-sized image box.
      if (ancho > W || alto > H || ancho < 2L || alto < 2L)
        stop("The certificate image box is outside supported dimensions.", call. = FALSE)
      if (is.null(cache)) {
        cache <- crear_cache_imagenes()
        on.exit(limpiar_cache_imagenes(cache), add = TRUE)
      }
      referencia <- if (length(campos_el) == 1L && is.list(referencias))
        referencias[[campos_el[[1L]]]] else NULL
      # Image elements take one field (or one fixed URL/path), not mixed text.
      if (length(campos_el) > 1L || (length(campos_el) == 1L &&
          !grepl("^\\{\\{\\s*[^{}]+\\s*\\}\\}$", trimws(el$texto), perl = TRUE)))
        stop("Image elements must contain a single {{field}} or image source.", call. = FALSE)
      recurso <- if (length(campos_el) == 1L) valores[[campos_el[[1L]]]] else txt
      ruta <- .ruta_imagen_word(recurso, referencia, cache, allow_local_images)
      .validar_imagen_word(ruta)
      capa <- .imagen_certificado(ruta, ancho, alto, el$image_fit %||% "fit")
      img <- magick::image_composite(img, capa, offset = .off(
        el$x / 100 * W - ancho / 2, el$y / 100 * H - alto / 2))
      next
    }
    tam_px <- max(6, (el$tam %||% 24) * W / 1000)
    if (identical(el$alineacion %||% "centro", "justificado")) {
      # An unspecified width becomes a centred, 65%-wide paragraph frame.
      ancho <- if ((el$ancho %||% 0) > 0) el$ancho else 65
      capa <- .texto_justificado_imagen(txt, ancho / 100 * W, tam_px,
        el$color %||% "#000000", el$fuente,
        isTRUE(el$negrita), isTRUE(el$cursiva))
      ci <- magick::image_info(capa)
      img <- magick::image_composite(img, capa,
        offset = .off(el$x / 100 * W - ci$width / 2,
                      el$y / 100 * H - ci$height / 2))
      next
    }
    if ((el$ancho %||% 0) > 0) {
      cpl <- max(8, floor((el$ancho / 100 * W) / (tam_px * 0.5)))
      txt <- paste(unlist(lapply(strsplit(txt, "\n", fixed = TRUE)[[1]], function(l) strwrap(l, width = cpl))), collapse = "\n")
    }
    nlin <- length(strsplit(txt, "\n", fixed = TRUE)[[1]])
    alin <- el$alineacion %||% "centro"
    grav <- switch(alin, izquierda = "west", derecha = "east", "center")
    lienzo <- magick::image_blank(W, ceiling(tam_px * 1.7 * nlin) + 30, color = "none")
    capa <- magick::image_annotate(lienzo, txt, gravity = grav, size = tam_px,
                                   color = el$color %||% "#000000", font = .fuente_im(el$fuente),
                                   weight = if (isTRUE(el$negrita)) 700 else 400,
                                   style = if (isTRUE(el$cursiva)) "italic" else "normal")
    capa <- magick::image_trim(capa)
    ci <- magick::image_info(capa)
    px <- el$x / 100 * W; py <- el$y / 100 * H
    izq <- switch(alin, izquierda = px, derecha = px - ci$width, px - ci$width / 2)
    arr <- py - ci$height / 2
    img <- magick::image_composite(img, capa, offset = .off(izq, arr))
  }
  img
}

imagen_a_pdf <- function(img, archivo) {
  info <- magick::image_info(img)
  # ISO A4 (mm / 25.4), preserving aspect ratio without stretching.
  horizontal <- info$width >= info$height
  ancho_in <- if (horizontal) 297 / 25.4 else 210 / 25.4
  alto_in <- if (horizontal) 210 / 25.4 else 297 / 25.4
  escala <- min(ancho_in / info$width, alto_in / info$height)
  grDevices::pdf(archivo, width = ancho_in, height = alto_in, title = "Chasqui")
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::grid.raster(grDevices::as.raster(img),
                    width = grid::unit(info$width * escala, "inches"),
                    height = grid::unit(info$height * escala, "inches"),
                    interpolate = TRUE)
  invisible(archivo)
}