# Read only image headers; do not decode an untrusted compressed raster to
# discover dimensions (which could otherwise decompress to huge allocations).
.u32be <- function(x) sum(as.double(as.integer(x)) * c(16777216, 65536, 256, 1))
.u16be <- function(x) sum(as.integer(x) * c(256, 1))
.dimensionar_imagen <- function(archivo, mime, max_pixels = 40000000) {
  con <- file(archivo, "rb")
  on.exit(close(con), add = TRUE)
  valid <- function(w, h) {
    if (!is.finite(w) || !is.finite(h) || w < 1 || h < 1 ||
        w > 15000 || h > 15000 || w * h > max_pixels)
      stop("Image dimensions exceed the supported limits.", call. = FALSE)
    c(width = as.integer(w), height = as.integer(h))
  }
  if (identical(mime, "image/jpeg")) {
    # Read sequentially from SOI; do not pre-read and rewind a buffered
    # binary connection. Each JPEG segment has a bounded 16-bit length.
    inicio <- readBin(con, what = "raw", n = 2L)
    if (!identical(as.integer(inicio), c(255L, 216L)))
      stop("The downloaded file is not a valid JPEG image.", call. = FALSE)
    for (j in seq_len(1000L)) {
      prefijo <- readBin(con, what = "raw", n = 1L)
      if (length(prefijo) != 1L || as.integer(prefijo[[1L]]) != 255L) break
      marcador <- readBin(con, what = "raw", n = 1L)
      while (length(marcador) == 1L && as.integer(marcador[[1L]]) == 255L)
        marcador <- readBin(con, what = "raw", n = 1L)
      if (length(marcador) != 1L) break
      tipo <- as.integer(marcador[[1L]])
      if (tipo %in% c(0x00L, 0xD9L, 0xDAL)) break
      if (tipo == 0x01L || (tipo >= 0xD0L && tipo <= 0xD7L)) next
      tam <- readBin(con, what = "raw", n = 2L)
      if (length(tam) != 2L) break
      longitud <- .u16be(tam)
      if (longitud < 2L) break
      if (tipo %in% c(0xC0L, 0xC1L, 0xC2L, 0xC3L, 0xC5L, 0xC6L,
                      0xC7L, 0xC9L, 0xCAL, 0xCBL, 0xCDL, 0xCEL, 0xCFL)) {
        if (longitud < 7L) break
        # SOF payload: precision (1), height (2), width (2).
        cuerpo <- readBin(con, what = "raw", n = 5L)
        if (length(cuerpo) != 5L) break
        return(valid(.u16be(cuerpo[4:5]), .u16be(cuerpo[2:3])))
      }
      # Consume the whole segment, including EXIF/ICC/APP markers, without
      # seek() on the buffered R file connection.
      salto <- as.integer(longitud - 2L)
      if (length(readBin(con, what = "raw", n = salto)) != salto) break
    }
    stop("JPEG dimensions could not be read.", call. = FALSE)
  }
  bytes <- readBin(con, what = "raw", n = 4096L)
  n <- length(bytes)
  ix <- as.integer(bytes)
  if (identical(mime, "image/png")) {
    if (n < 24L || !identical(ix[1:8], c(137L,80L,78L,71L,13L,10L,26L,10L)) ||
        !identical(rawToChar(bytes[13:16]), "IHDR"))
      stop("The downloaded file is not a valid PNG image.", call. = FALSE)
    return(valid(.u32be(bytes[17:20]), .u32be(bytes[21:24])))
  }
  if (identical(mime, "image/webp")) {
    if (n < 30L || !identical(rawToChar(bytes[1:4]), "RIFF") ||
        !identical(rawToChar(bytes[9:12]), "WEBP"))
      stop("The downloaded file is not a valid WebP image.", call. = FALSE)
    mode <- rawToChar(bytes[13:16])
    if (identical(mode, "VP8X")) {
      w <- sum(ix[25:27] * c(1,256,65536)) + 1
      h <- sum(ix[28:30] * c(1,256,65536)) + 1
    } else if (identical(mode, "VP8L")) {
      if (ix[[21L]] != 47L) stop("Invalid lossless WebP header.", call. = FALSE)
      w <- 1 + ix[[22L]] + bitwShiftL(bitwAnd(ix[[23L]], 63L), 8L)
      h <- 1 + bitwShiftR(ix[[23L]], 6L) + bitwShiftL(ix[[24L]], 4L) +
        bitwShiftL(bitwAnd(ix[[25L]], 15L), 12L)
    } else if (identical(mode, "VP8 ")) {
      if (!identical(ix[24:26], c(157L,1L,42L)))
        stop("Invalid WebP frame header.", call. = FALSE)
      w <- bitwAnd(ix[[27L]] + 256L * ix[[28L]], 16383L)
      h <- bitwAnd(ix[[29L]] + 256L * ix[[30L]], 16383L)
    } else stop("Unsupported WebP header.", call. = FALSE)
    return(valid(w, h))
  }
  stop("Unsupported image media type.", call. = FALSE)
}

.tipo_imagen_firma <- function(archivo) {
  b <- readBin(archivo, "raw", n = 16L)
  if (length(b) >= 8L && identical(as.integer(b[1:8]),
                                    c(137L,80L,78L,71L,13L,10L,26L,10L))) return("image/png")
  if (length(b) >= 3L && identical(as.integer(b[1:3]), c(255L,216L,255L))) return("image/jpeg")
  if (length(b) >= 12L && identical(rawToChar(b[1:4]), "RIFF") &&
      identical(rawToChar(b[9:12]), "WEBP")) return("image/webp")
  NA_character_
}

