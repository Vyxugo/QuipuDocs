# Read image headers without decoding potentially large raster data.

.read_uint16_be <- function(bytes) {
  sum(as.double(as.integer(bytes)) * c(256, 1))
}

.read_uint32_be <- function(bytes) {
  sum(as.double(as.integer(bytes)) * c(16777216, 65536, 256, 1))
}

.read_uint32_le <- function(bytes) {
  sum(as.double(as.integer(bytes)) * c(1, 256, 65536, 16777216))
}

# Return bounded, named pixel dimensions for a supported image header.
.detect_image_dimensions <- function(path, mime, max_pixels = 40000000) {
  if (!is.character(path) || length(path) != 1L || is.na(path) ||
      !nzchar(path) || !file.exists(path) || dir.exists(path)) {
    abort_quipu("errors.invalid_image_path")
  }
  if (!is.character(mime) || length(mime) != 1L || is.na(mime) ||
      !(mime %in% c("image/jpeg", "image/png", "image/webp"))) {
    abort_quipu("errors.unsupported_image_mime")
  }
  if (!is.numeric(max_pixels) || length(max_pixels) != 1L ||
      is.na(max_pixels) || !is.finite(max_pixels) || max_pixels < 1) {
    abort_quipu("errors.invalid_max_pixels")
  }

  validate_dimensions <- function(width, height) {
    if (!is.finite(width) || !is.finite(height) ||
        width < 1 || height < 1 || width > 15000 || height > 15000 ||
        width * height > max_pixels) {
      abort_quipu("errors.image_too_large")
    }
    c(width = as.integer(width), height = as.integer(height))
  }

  connection <- suppressWarnings(tryCatch(
    file(path, open = "rb"),
    error = function(error) abort_quipu("errors.image_open_failed")
  ))
  on.exit(close(connection), add = TRUE)

  if (identical(mime, "image/jpeg")) {
    signature <- readBin(connection, what = "raw", n = 2L)
    if (!identical(as.integer(signature), c(255L, 216L))) {
      abort_quipu("errors.invalid_jpeg_signature")
    }

    # JPEG segments are bounded to 65535 bytes; consume them in small blocks.
    skip_segment <- function(size) {
      while (size > 0L) {
        amount <- min(size, 8192L)
        if (length(readBin(connection, what = "raw", n = amount)) != amount) {
          return(FALSE)
        }
        size <- size - amount
      }
      TRUE
    }

    frame_markers <- c(
      0xC0L, 0xC1L, 0xC2L, 0xC3L, 0xC5L, 0xC6L, 0xC7L,
      0xC9L, 0xCAL, 0xCBL, 0xCDL, 0xCEL, 0xCFL
    )

    for (segment_index in seq_len(1000L)) {
      prefix <- readBin(connection, what = "raw", n = 1L)
      if (length(prefix) != 1L || as.integer(prefix) != 255L) {
        break
      }

      marker <- readBin(connection, what = "raw", n = 1L)
      while (length(marker) == 1L && as.integer(marker) == 255L) {
        marker <- readBin(connection, what = "raw", n = 1L)
      }
      if (length(marker) != 1L) {
        break
      }

      marker_code <- as.integer(marker)
      if (marker_code %in% c(0x00L, 0xD9L, 0xDAL)) {
        break
      }
      if (marker_code == 0x01L ||
          (marker_code >= 0xD0L && marker_code <= 0xD7L)) {
        next
      }

      length_bytes <- readBin(connection, what = "raw", n = 2L)
      if (length(length_bytes) != 2L) {
        break
      }
      segment_length <- .read_uint16_be(length_bytes)
      if (segment_length < 2L) {
        break
      }

      if (marker_code %in% frame_markers) {
        if (segment_length < 7L) {
          break
        }
        frame <- readBin(connection, what = "raw", n = 5L)
        if (length(frame) != 5L) {
          break
        }
        return(validate_dimensions(
          .read_uint16_be(frame[4:5]),
          .read_uint16_be(frame[2:3])
        ))
      }

      if (!skip_segment(as.integer(segment_length - 2L))) {
        break
      }
    }

    abort_quipu("errors.jpeg_dimensions_missing")
  }

  header <- readBin(connection, what = "raw", n = 33L)
  size <- length(header)
  bytes <- as.integer(header)

  if (identical(mime, "image/png")) {
    png_signature <- c(137L, 80L, 78L, 71L, 13L, 10L, 26L, 10L)
    if (size < 33L || !identical(bytes[1:8], png_signature) ||
        .read_uint32_be(header[9:12]) != 13 ||
        !identical(rawToChar(header[13:16]), "IHDR")) {
      abort_quipu("errors.invalid_png_signature")
    }
    return(validate_dimensions(
      .read_uint32_be(header[17:20]),
      .read_uint32_be(header[21:24])
    ))
  }

  if (size < 20L || !identical(rawToChar(header[1:4]), "RIFF") ||
      !identical(rawToChar(header[9:12]), "WEBP")) {
    abort_quipu("errors.invalid_webp_signature")
  }

  riff_size <- .read_uint32_le(header[5:8])
  chunk_size <- .read_uint32_le(header[17:20])
  file_size <- file.info(path)$size
  if (!is.finite(file_size) ||
      riff_size < 12 + chunk_size + (chunk_size %% 2) ||
      riff_size + 8 > file_size) {
    abort_quipu("errors.invalid_webp_container")
  }

  encoding <- rawToChar(header[13:16])
  if (identical(encoding, "VP8X")) {
    if (size < 30L || chunk_size < 10) {
      abort_quipu("errors.invalid_webp_extended")
    }
    width <- 1 + sum(bytes[25:27] * c(1, 256, 65536))
    height <- 1 + sum(bytes[28:30] * c(1, 256, 65536))
  } else if (identical(encoding, "VP8L")) {
    if (size < 25L || chunk_size < 5 || bytes[[21L]] != 47L ||
        bitwShiftR(bytes[[25L]], 5L) != 0L) {
      abort_quipu("errors.invalid_webp_lossless")
    }
    width <- 1L + bytes[[22L]] +
      bitwShiftL(bitwAnd(bytes[[23L]], 63L), 8L)
    height <- 1L + bitwShiftR(bytes[[23L]], 6L) +
      bitwShiftL(bytes[[24L]], 2L) +
      bitwShiftL(bitwAnd(bytes[[25L]], 15L), 10L)
  } else if (identical(encoding, "VP8 ")) {
    if (size < 30L || chunk_size < 10 ||
        !identical(bytes[24:26], c(157L, 1L, 42L))) {
      abort_quipu("errors.invalid_webp_lossy")
    }
    width <- bitwAnd(bytes[[27L]] + 256L * bytes[[28L]], 16383L)
    height <- bitwAnd(bytes[[29L]] + 256L * bytes[[30L]], 16383L)
  } else {
    abort_quipu("errors.unsupported_webp_header")
  }

  validate_dimensions(width, height)
}

# Identify a file's image MIME type from its leading bytes.
.image_signature_type <- function(path) {
  if (!is.character(path) || length(path) != 1L || is.na(path) ||
      !nzchar(path) || !file.exists(path) || dir.exists(path)) {
    abort_quipu("errors.invalid_image_path")
  }

  connection <- suppressWarnings(tryCatch(
    file(path, open = "rb"),
    error = function(error) abort_quipu("errors.image_open_failed")
  ))
  on.exit(close(connection), add = TRUE)
  signature <- readBin(connection, what = "raw", n = 12L)
  size <- length(signature)

  if (size >= 8L && identical(
    as.integer(signature[1:8]),
    c(137L, 80L, 78L, 71L, 13L, 10L, 26L, 10L)
  )) {
    return("image/png")
  }
  if (size >= 3L && identical(
    as.integer(signature[1:3]), c(255L, 216L, 255L)
  )) {
    return("image/jpeg")
  }
  if (size >= 12L && identical(rawToChar(signature[1:4]), "RIFF") &&
      identical(rawToChar(signature[9:12]), "WEBP")) {
    return("image/webp")
  }

  NA_character_
}
