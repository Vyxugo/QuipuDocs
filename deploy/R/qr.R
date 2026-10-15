es_campo_qr <- function(campos) {
  grepl("^qr($|_)", normalizar_nombre(campos))
}

generar_qr <- function(texto, archivo = NULL, tam = 400, color = "#000000", fondo = "#FFFFFF",
                       margen = 2, correccion = c("M", "L", "Q", "H")) {
  correccion <- match.arg(correccion)
  texto <- trimws(as.character(texto)[1])
  if (is.na(texto) || !nzchar(texto)) stop("The QR code needs a link or a text.", call. = FALSE)
  if (!requireNamespace("qrcode", quietly = TRUE))
    stop("To create QR codes install the 'qrcode' package: install.packages(\"qrcode\")", call. = FALSE)
  m <- qrcode::qr_code(texto, ecl = correccion)
  n <- nrow(m)
  oscuro <- matrix(as.logical(m), nrow = n)
  k <- max(0L, as.integer(margen))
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
