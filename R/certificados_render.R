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

# Fase 6 / Entrega 7: raster dimensions at the intended print resolution.
# Certificate PDF already fits the content into ISO A4; use that same physical
# reference for PNG/JPG. Render directly at target width so text/QR assets are
# drawn again at the chosen DPI, rather than upscaling a finished certificate.
.validar_dpi_certificado <- function(dpi) {
  if (!is.numeric(dpi) || length(dpi) != 1L || is.na(dpi) ||
      !is.finite(dpi) || dpi != round(dpi) || dpi < 72 || dpi > 1200)
    stop("Certificate DPI must be a whole number between 72 and 1200.", call. = FALSE)
  as.integer(dpi)
}

.dimensiones_certificado_dpi <- function(fondo, dpi = 300) {
  dpi <- .validar_dpi_certificado(dpi)
  info <- magick::image_info(magick::image_read(fondo))
  if (nrow(info) < 1L || info$width[[1L]] < 1L || info$height[[1L]] < 1L)
    stop("The certificate background has no valid dimensions.", call. = FALSE)
  W <- info$width[[1L]]; H <- info$height[[1L]]
  horizontal <- W >= H
  ancho_in <- if (horizontal) 297 / 25.4 else 210 / 25.4
  alto_in <- if (horizontal) 210 / 25.4 else 297 / 25.4
  escala <- min(ancho_in / W, alto_in / H) * dpi
  ancho <- as.integer(round(W * escala))
  alto <- as.integer(round(H * escala))
  # At large DPI prevent unbounded memory consumption on arbitrary backgrounds.
  if (!is.finite(ancho * as.double(alto)) || ancho * as.double(alto) > 160e6)
    stop("The requested DPI exceeds the certificate rendering pixel limit.", call. = FALSE)
  c(width = max(1L, ancho), height = max(1L, alto))
}

imagen_a_pdf <- function(img, archivo) {
  info <- magick::image_info(img)
  # ISO A4 (mm / 25.4), preserving aspect ratio without stretching.
  horizontal <- info$width >= info$height
  ancho_in <- if (horizontal) 297 / 25.4 else 210 / 25.4
  alto_in <- if (horizontal) 210 / 25.4 else 297 / 25.4
  escala <- min(ancho_in / info$width, alto_in / info$height)
  grDevices::pdf(archivo, width = ancho_in, height = alto_in, title = "Quipu")
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::grid.raster(grDevices::as.raster(img),
                    width = grid::unit(info$width * escala, "inches"),
                    height = grid::unit(info$height * escala, "inches"),
                    interpolate = TRUE)
  invisible(archivo)
}