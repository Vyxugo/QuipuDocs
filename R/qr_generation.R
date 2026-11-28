#' Identify QR template fields
#'
#' A field is recognized as a QR field when its normalized name is `qr` or
#' begins with `qr_`. For example, `QR Web` becomes `qr_web` and matches.
#'
#' @param fields Character vector of template field names.
#' @return A logical vector with one value per input field.
#' @export
#' @examples
#' is_qr_field(c("qr", "QR Web", "name"))
is_qr_field <- function(fields) {
  normalized <- normalize_field_name(fields)
  !is.na(normalized) & grepl("^qr($|_)", normalized)
}

# Validate one QR colour, including eight-digit hexadecimal alpha values.
.validate_qr_color <- function(value, key) {
  if (!is.character(value) || length(value) != 1L ||
      is.na(value) || !nzchar(value)) {
    abort_quipu(key)
  }

  valid <- tryCatch({
    grDevices::col2rgb(value, alpha = TRUE)
    TRUE
  }, error = function(error) FALSE)

  if (!valid) {
    abort_quipu(key)
  }
  value
}

#' Generate a QR code as an image or PNG file
#'
#' Encodes a text value into a QR code. Uses a four-module quiet zone by
#' default. Colours can be named R colours or hexadecimal values, including
#' an alpha channel (for example, `"#FFFFFF00"`). If `file` is omitted, the
#' generated `magick-image` object is returned without writing to disk.
#'
#' All expected failures use localizable Quipu condition keys. Shiny callers
#' should format caught conditions with `format_quipu_condition()` and the
#' language selected for that session.
#'
#' @param text A single non-empty text value to encode.
#' @param file Optional destination path ending in `.png`.
#' @param size Output image width and height in pixels (1 to 8192).
#' @param color Colour of dark QR modules; defaults to black.
#' @param background Colour of light modules; defaults to white.
#' @param margin Non-negative integer of blank modules around the QR symbol.
#' @param correction Error correction level: `"L"`, `"M"`, `"Q"` or `"H"`.
#' @return A `magick-image` object, invisibly if saved to `file`.
#' @export
#' @examples
#' \dontrun{
#' image <- generate_qr("https://github.com/Vyxugo/QuipuDocs")
#' generate_qr("https://example.org", tempfile(fileext = ".png"))
#' }
generate_qr <- function(text, file = NULL, size = 400L,
                        color = "#000000", background = "#FFFFFF",
                        margin = 4L, correction = "M") {
  if (!is.atomic(text) || length(text) != 1L || is.na(text)) {
    abort_quipu("errors.qr_text_required")
  }
  text <- trimws(as.character(text))
  if (!nzchar(text)) {
    abort_quipu("errors.qr_text_required")
  }

  if (!is.numeric(size) || length(size) != 1L || is.na(size) ||
      !is.finite(size) || size != floor(size) ||
      size < 1L || size > 8192L) {
    abort_quipu("errors.qr_invalid_size")
  }
  if (!is.numeric(margin) || length(margin) != 1L || is.na(margin) ||
      !is.finite(margin) || margin != floor(margin) ||
      margin < 0L || margin > 256L) {
    abort_quipu("errors.qr_invalid_margin")
  }
  if (!is.character(correction) || length(correction) != 1L ||
      is.na(correction) || !(correction %in% c("L", "M", "Q", "H"))) {
    abort_quipu("errors.qr_invalid_correction")
  }
  if (!is.null(file) &&
      (!is.character(file) || length(file) != 1L || is.na(file) ||
       !nzchar(trimws(file)) || !grepl("\\.png$", file, ignore.case = TRUE))) {
    abort_quipu("errors.qr_invalid_output_path")
  }

  color <- .validate_qr_color(color, "errors.qr_invalid_color")
  background <- .validate_qr_color(background,
                                   "errors.qr_invalid_background")

  if (!requireNamespace("qrcode", quietly = TRUE)) {
    abort_quipu("errors.qr_package_missing")
  }
  if (!requireNamespace("magick", quietly = TRUE)) {
    abort_quipu("errors.qr_image_package_missing")
  }

  image <- tryCatch({
    qr_matrix <- qrcode::qr_code(text, ecl = correction)
    if (!is.matrix(qr_matrix) || nrow(qr_matrix) == 0L ||
        nrow(qr_matrix) != ncol(qr_matrix) ||
        anyNA(qr_matrix)) {
      abort_quipu("errors.qr_encode_failed")
    }

    offset <- as.integer(margin)
    modules <- nrow(qr_matrix)
    canvas <- matrix(FALSE, modules + 2L * offset,
                     modules + 2L * offset)
    canvas[offset + seq_len(modules), offset + seq_len(modules)] <-
      as.logical(qr_matrix)

    pixels <- matrix(ifelse(canvas, color, background), nrow = nrow(canvas))
    image <- magick::image_read(grDevices::as.raster(pixels))
    magick::image_resize(
      image,
      sprintf("%dx%d!", as.integer(size), as.integer(size)),
      filter = "point"
    )
  }, error = function(error) {
    if (inherits(error, "quipu_condition")) {
      stop(error)
    }
    abort_quipu("errors.qr_encode_failed")
  })

  if (is.null(file)) {
    return(image)
  }

  directory <- dirname(file)
  if (!dir.exists(directory)) {
    created <- suppressWarnings(dir.create(directory, recursive = TRUE,
                                          showWarnings = FALSE))
    if (!isTRUE(created) && !dir.exists(directory)) {
      abort_quipu("errors.qr_output_directory_failed")
    }
  }

  tryCatch({
    magick::image_write(image, path = file, format = "png")
    if (!file.exists(file) || is.na(file.info(file)$size) ||
        file.info(file)$size <= 0) {
      abort_quipu("errors.qr_write_failed")
    }
  }, error = function(error) {
    if (inherits(error, "quipu_condition")) {
      stop(error)
    }
    abort_quipu("errors.qr_write_failed")
  })
  invisible(image)
}
