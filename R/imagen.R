#' Create a design element for an image template
#'
#' Positions are percentages of the image (0-100) and mark the element center.
#' Text can contain fields, e.g. `"Se otorga a {{participante}}"`.
#'
#' @param texto Fixed text and/or text with fields `{{...}}`.
#' @param x,y Position in percent.
#' @param tam Size, relative to a 1000 px wide image (40 = large, 20 = normal).
#' @param color Hexadecimal color.
#' @param alineacion "centro", "izquierda" or "derecha".
#' @param fuente "serif", "sans", "mono" or an installed font name.
#' @param negrita,cursiva `TRUE` or `FALSE`.
#' @param ancho Maximum block width in percent (0 = no wrapping).
#' @param tipo `"texto"` (default) or `"qr"`: draws a QR code of `texto`.
#' @return List describing the element.
#'
#' @name diseno_imagen
#' @usage diseno_imagen(texto, x = 50, y = 50, tam = 24, color = "#000000",
#'   alineacion = c("centro", "izquierda", "derecha"), fuente = "serif",
#'   negrita = FALSE, cursiva = FALSE, ancho = 0, tipo = c("texto", "qr"))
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
#' Writes every element (text or QR code) on top of the background, replacing the
#' fields `{{...}}` with `valores`.
#'
#' @param fondo Path to the background image (PNG or JPG).
#' @param elementos List of elements (see `diseno_imagen()`).
#' @param valores Named list with the data of one row.
#' @param ancho_salida If given, shrinks the image to this width in pixels
#'   (preview).
#' @return A `magick-image` object.
#'
#' @name renderizar_imagen
#' @usage renderizar_imagen(fondo, elementos, valores = list(),
#'   ancho_salida = NULL)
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
                          alineacion = c("centro", "izquierda", "derecha"),
                          fuente = "serif", negrita = FALSE, cursiva = FALSE, ancho = 0,
                          tipo = c("texto", "qr")) {
  list(texto = texto, x = x, y = y, tam = tam, color = color,
       alineacion = match.arg(alineacion), fuente = fuente,
       negrita = isTRUE(negrita), cursiva = isTRUE(cursiva), ancho = ancho,
       tipo = match.arg(tipo))
}

guardar_diseno <- function(elementos, archivo, imagen = "") {
  jsonlite::write_json(list(imagen = imagen, elementos = elementos), archivo,
                       auto_unbox = TRUE, pretty = TRUE)
  invisible(archivo)
}

leer_diseno <- function(archivo) {
  x <- jsonlite::read_json(archivo, simplifyVector = FALSE)
  els <- x$elementos %||% x
  lapply(els, function(e) do.call(diseno_imagen, e[intersect(names(e), names(formals(diseno_imagen)))]))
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

renderizar_imagen <- function(fondo, elementos, valores = list(), ancho_salida = NULL) {
  img <- magick::image_read(fondo)
  if (!is.null(ancho_salida)) img <- magick::image_scale(img, as.character(ancho_salida))
  info <- magick::image_info(img); W <- info$width; H <- info$height
  for (el in elementos) {
    txt <- rellenar_texto(el$texto, valores)
    if (!nzchar(trimws(txt))) next
    if (identical(el$tipo %||% "texto", "qr")) {
      lado <- max(24, round((el$tam %||% 100) * W / 1000))
      qr <- tryCatch(
        generar_qr(txt, tam = lado, color = el$color %||% "#000000"),
        error = function(e) {
          warning("Could not draw image QR: ", conditionMessage(e), call. = FALSE)
          NULL
        }
      )
      if (is.null(qr)) next
      img <- magick::image_composite(img, qr, offset = .off(el$x / 100 * W - lado / 2, el$y / 100 * H - lado / 2))
      next
    }
    tam_px <- max(6, (el$tam %||% 24) * W / 1000)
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