#' Normalize a field render type
#'
#' Converts supported English and Spanish labels to the internal values
#' `"text"`, `"qr"`, or `"image"`.
#'
#' @param x A single render type label.
#' @return A single normalized render type.
#' @keywords internal
normalize_render_type <- function(x) {
  if (!(is.character(x) || is.factor(x)) ||
      length(x) != 1L || is.na(x) || !nzchar(trimws(as.character(x)))) {
    abort_quipu("errors.empty_render_type")
  }

  value <- normalize_field_name(as.character(x))
  aliases <- c(
    text = "text",
    texto = "text",
    qr = "qr",
    qr_code = "qr",
    qrcode = "qr",
    codigo_qr = "qr",
    image = "image",
    imagen = "image"
  )

  if (!(value %in% names(aliases))) {
    abort_quipu("errors.unsupported_render_type", as.character(x))
  }

  unname(aliases[[value]])
}

# Detect content before choosing its default representation.
.detect_column_content <- function(x, max_sample = 50L) {
  if (!is.numeric(max_sample) || length(max_sample) != 1L ||
      is.na(max_sample) || !is.finite(max_sample) ||
      max_sample < 1 || max_sample != floor(max_sample) ||
      max_sample > .Machine$integer.max) {
    abort_quipu("errors.invalid_sample_size")
  }

  if (length(x) == 0L) {
    return("empty")
  }

  if (inherits(x, "Date") || inherits(x, "POSIXt")) {
    return(if (all(is.na(x))) "empty" else "date")
  }

  if (is.numeric(x)) {
    return(if (all(is.na(x))) "empty" else "number")
  }

  if (is.list(x) || !is.atomic(x)) {
    return("mixed")
  }

  candidate_count <- as.integer(min(length(x), 3 * as.double(max_sample)))
  positions <- unique(as.integer(round(seq(
    1, length(x), length.out = candidate_count
  ))))
  candidates <- x[positions]
  values <- trimws(as.character(candidates))
  valid <- which(!is.na(candidates) & !is.na(values) & nzchar(values))

  if (length(valid) == 0L) {
    return("empty")
  }

  if (length(valid) > max_sample) {
    sample_positions <- unique(as.integer(round(seq(
      1, length(valid), length.out = max_sample
    ))))
    valid <- valid[sample_positions]
  }

  content_types <- vapply(
    values[valid], .classify_image_url, character(1), USE.NAMES = FALSE
  )

  if (length(unique(content_types)) == 1L) {
    return(content_types[[1L]])
  }

  "mixed"
}

#' Infer a field render type from detected content
#'
#' Web links default to QR codes. Image URLs and embedded images default
#' to images. Other content, including unknown content, defaults to text.
#'
#' @param detected_content A single detected content label.
#' @return `"text"`, `"qr"`, or `"image"`.
#' @keywords internal
infer_render_type <- function(detected_content) {
  if (!(is.character(detected_content) || is.factor(detected_content)) ||
      length(detected_content) != 1L || is.na(detected_content)) {
    return("text")
  }

  content <- tolower(trimws(as.character(detected_content)))

  if (content %in% c("image_url", "embedded_image")) {
    return("image")
  }
  if (identical(content, "web_url")) {
    return("qr")
  }

  "text"
}

#' Create a field mapping
#'
#' Stores the template field, source, detected content, chosen render type,
#' and additional options in a `quipu_field_mapping` object.
#'
#' @param field A non-empty template field name.
#' @param source An optional non-empty source name or identifier.
#' @param detected_content A detected content type, such as `"text"`,
#'   `"web_url"`, or `"image_url"`.
#' @param render_as An optional render type; inferred when `NULL`.
#' @param options A list of field-specific options.
#' @return A `quipu_field_mapping` object.
#' @keywords internal
new_field_mapping <- function(
    field,
    source = NULL,
    detected_content = "text",
    render_as = NULL,
    options = list()
) {
  if (!is.character(field) || length(field) != 1L ||
      is.na(field) || !nzchar(trimws(field))) {
    abort_quipu("errors.invalid_mapping_field")
  }

  if (!is.null(source) &&
      (!is.character(source) || length(source) != 1L ||
       is.na(source) || !nzchar(trimws(source)))) {
    abort_quipu("errors.invalid_mapping_source")
  }

  if (!is.character(detected_content) ||
      length(detected_content) != 1L || is.na(detected_content)) {
    abort_quipu("errors.invalid_detected_content")
  }

  content <- tolower(trimws(detected_content))
  supported_content <- c(
    "text", "number", "date", "web_url", "image_url",
    "embedded_image", "empty", "mixed"
  )
  if (!(content %in% supported_content)) {
    abort_quipu("errors.unsupported_detected_content", detected_content)
  }

  if (!is.list(options)) {
    abort_quipu("errors.invalid_mapping_options")
  }

  selected_render_type <- if (is.null(render_as)) {
    infer_render_type(content)
  } else {
    normalize_render_type(render_as)
  }

  mapping <- list(
    field = trimws(field),
    source = if (is.null(source)) NULL else trimws(source),
    detected_content = content,
    render_as = selected_render_type,
    options = options
  )
  class(mapping) <- c("quipu_field_mapping", "list")
  mapping
}

#' Check whether an object is a Quipu field mapping
#'
#' @param x Any R object.
#' @return `TRUE` for `quipu_field_mapping` objects, otherwise `FALSE`.
#' @keywords internal
is_field_mapping <- function(x) {
  is.list(x) && inherits(x, "quipu_field_mapping")
}

# Resolve default render types and explicit per-field overrides.
.resolve_field_render_types <- function(fields, render_as = NULL) {
  fields <- normalize_field_name(fields)
  if (anyNA(fields) || any(!nzchar(fields))) {
    abort_quipu("errors.empty_template_fields")
  }

  fields <- unique(fields)
  types <- stats::setNames(rep("text", length(fields)), fields)
  types[is_qr_field(fields)] <- "qr"

  if (is.null(render_as) || length(render_as) == 0L) {
    return(types)
  }

  override_names <- names(render_as)
  if (is.null(override_names) || anyNA(override_names) ||
      any(!nzchar(trimws(override_names)))) {
    abort_quipu("errors.unnamed_render_types")
  }

  keys <- normalize_field_name(override_names)
  if (any(!nzchar(keys)) || anyDuplicated(keys)) {
    abort_quipu("errors.duplicate_render_fields")
  }

  for (i in seq_along(keys)) {
    if (keys[[i]] %in% fields) {
      types[[keys[[i]]]] <- normalize_render_type(render_as[[i]])
    }
  }

  types
}
