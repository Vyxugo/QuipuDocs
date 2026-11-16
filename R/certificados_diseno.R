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
#' library(quipu)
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
#' library(quipu)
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
#' library(quipu)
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
#' library(quipu)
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
#' library(quipu)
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

