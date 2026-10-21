#' Detect which fields are QR codes
#'
#' A field is a QR code when its normalized name is `qr` or starts with `qr_`
#' (e.g. `{{qr_enlace}}`). In a Word template that text is replaced by the QR
#' image drawn from the value of the field, usually a link coming from a table
#' column.
#'
#' @param campos Vector of field names.
#' @return Logical vector, one value per field.
#'
#' @name es_campo_qr
#' @usage es_campo_qr(campos)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' es_campo_qr(c("qr_enlace", "nombre"))
NULL

#' Generate a QR code
#'
#' Creates the image of a QR code from a link or a text. Needs the `qrcode`
#' package (`install.packages("qrcode")`).
#'
#' @param texto Link or text stored in the QR code, e.g.
#'   `"https://vyxugo.github.io/chasqui/"`.
#' @param archivo Path of a .png where to save it. If `NULL`, the image is only
#'   returned.
#' @param tam Side of the image in pixels.
#' @param color Color of the squares (hexadecimal).
#' @param fondo Background color (hexadecimal, e.g. `#FFFFFF`). Use
#'   `#FFFFFF00` for a fully transparent quiet zone and light modules.
#' @param margen Blank modules around the QR code. The default of 4
#'   provides the standard quiet zone for QR scanning.
#' @param correccion Error correction level: `"L"`, `"M"`, `"Q"` or `"H"`.
#' @return A `magick-image` object (invisible if saved to `archivo`).
#'
#' @name generar_qr
#' @usage generar_qr(texto, archivo = NULL, tam = 400, color = "#000000",
#'   fondo = "#FFFFFF", margen = 4, correccion = c("M", "L", "Q", "H"))
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' generar_qr("https://vyxugo.github.io/chasqui/", tempfile(fileext = ".png"))
NULL

es_campo_qr <- function(campos) {
  grepl("^qr($|_)", normalizar_nombre(campos))
}

generar_qr <- function(texto, archivo = NULL, tam = 400, color = "#000000", fondo = "#FFFFFF",
                       margen = 4, correccion = c("M", "L", "Q", "H")) {
  correccion <- match.arg(correccion)
  texto <- trimws(as.character(texto)[1])
  if (is.na(texto) || !nzchar(texto)) stop("The QR code needs a link or a text.", call. = FALSE)
  if (!requireNamespace("qrcode", quietly = TRUE))
    stop("To create QR codes install the 'qrcode' package: install.packages(\"qrcode\")", call. = FALSE)
  m <- qrcode::qr_code(texto, ecl = correccion)
  n <- nrow(m)
  oscuro <- matrix(as.logical(m), nrow = n)
  if (length(margen) != 1L || is.na(margen) || !is.finite(margen) ||
      margen < 0 || margen != floor(margen)) {
    stop("QR margin must be a non-negative whole number.", call. = FALSE)
  }
  k <- as.integer(margen)
  lienzo <- matrix(FALSE, n + 2L * k, n + 2L * k)
  lienzo[k + seq_len(n), k + seq_len(n)] <- oscuro
  colores <- matrix(ifelse(lienzo, color, fondo), nrow = nrow(lienzo))
  img <- magick::image_read(grDevices::as.raster(colores))
  img <- magick::image_resize(img, sprintf("%dx%d!", as.integer(tam), as.integer(tam)), filter = "point")
  if (is.null(archivo)) return(img)
  dir.create(dirname(archivo), showWarnings = FALSE, recursive = TRUE)
  magick::image_write(img, archivo, format = "png")
  invisible(img)
}