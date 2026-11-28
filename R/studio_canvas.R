# Browser-only previews use percentages and immutable element identifiers.
# Exporting final PNG/PDF certificates is handled by certificate_render.R.

.studio_image_data_uri <- function(image) {
  paste0("data:image/png;base64,",
         jsonlite::base64_enc(magick::image_write(image, format = "png")))
}

.studio_background_image <- function(path, max_width = 1500L) {
  if (!is.character(path) || length(path) != 1L || is.na(path) ||
      !file.exists(path) || !.design_scalar_number(max_width, 200, 3000)) {
    abort_quipu("errors.design_invalid_background")
  }
  image <- tryCatch(magick::image_read(path), error = function(error) NULL)
  if (is.null(image) || !length(image)) {
    abort_quipu("errors.design_invalid_background")
  }
  image <- image[1L]
  dimensions <- magick::image_info(image)
  if (dimensions$width > max_width) {
    image <- magick::image_scale(image, as.character(max_width))
    dimensions <- magick::image_info(image)
  }
  list(src = .studio_image_data_uri(image),
       width = dimensions$width[[1L]], height = dimensions$height[[1L]])
}

.studio_render_text <- function(element, values, unassigned = character()) {
  fields <- extract_text_fields(element$text)
  replacements <- values
  for (name in names(replacements)) {
    value <- replacements[[name]]
    if (is.list(value) && identical(value$status, "ok") &&
        is.character(value$local_path) && length(value$local_path) == 1L) {
      replacements[[name]] <- value$local_path
    }
  }
  for (field in fields) {
    value <- replacements[[field]]
    if (field %in% unassigned &&
        (is.null(value) || length(value) != 1L || is.na(value) ||
         !nzchar(trimws(as.character(value))))) {
      replacements[[field]] <- paste0("{{", field, "}}")
    }
  }
  fill_text_template(element$text, replacements)
}

.studio_render_element <- function(element, values, canvas_width = 1100L,
                                   canvas_height = 750L, cache_dir = NULL,
                                   unassigned = character(), language = "en") {
  language <- .validate_quipu_language(language)
  kind <- element$type
  text <- .studio_render_text(element, values, unassigned)
  asset <- NULL
  error_key <- NULL
  text_image <- NULL
  text_image_width <- NULL
  text_image_height <- NULL
  text_image_state <- NULL
  if (identical(kind, "text") && nzchar(text)) {
    # The editor displays the exact layer used by PDF export, rendered at
    # the same output dimensions. Only the browser's handles remain HTML.
    layer <- .certificate_text_layer(element, text, canvas_width, canvas_height)
    dimensions <- magick::image_info(layer)
    text_image <- .studio_image_data_uri(layer)
    text_image_width <- dimensions$width[[1L]]
    text_image_height <- dimensions$height[[1L]]
    text_image_state <- list(text = text, size = element$size,
      color = element$color, font = element$font,
      alignment = element$alignment, bold = element$bold,
      italic = element$italic, text_width = element$text_width,
      text_height = element$text_height,
      x = if (element$text_width <= 0) element$x else NULL)
  }
  if (identical(kind, "qr")) {
    if (!nzchar(trimws(text)) ||
        grepl("^\\{\\{[^{}]+\\}\\}$", text)) {
      error_key <- "errors.studio_qr_empty"
    } else {
      asset <- tryCatch({
        side <- max(24L, as.integer(round(element$size * canvas_width / 1000)))
        qr <- generate_qr(text, size = side, color = element$color,
                          background = if (identical(element$qr_background,
                                                    "transparent")) "#FFFFFF00"
                                       else "#FFFFFF")
        .studio_image_data_uri(qr)
      }, error = function(error) NULL)
      if (is.null(asset)) error_key <- "errors.studio_qr_unavailable"
    }
  }
  if (identical(kind, "image")) {
    fields <- extract_text_fields(element$text)
    one_field <- length(fields) == 0L ||
      (length(fields) == 1L &&
       identical(trimws(element$text), paste0("{{", fields[[1L]], "}}")))
    if (!one_field) {
      error_key <- "errors.studio_image_one_field"
    } else {
      asset <- tryCatch({
        references <- attr(values, "quipu_image_refs")
        reference <- if (length(fields) == 1L && is.list(references)) {
          references[[fields[[1L]]]]
        } else NULL
        value <- if (length(fields) == 1L) values[[fields[[1L]]]] else text
        path <- .word_image_path(value, reference, cache_dir,
                                 allow_local_images = FALSE)
        .validate_word_image(path)
        width <- max(2L, as.integer(round(canvas_width * element$image_width / 100)))
        height <- max(2L, as.integer(round(canvas_height * element$image_height / 100)))
        .studio_image_data_uri(.draw_certificate_image(path, width, height,
                                                       element$image_fit))
      }, error = function(error) NULL)
      if (is.null(asset)) error_key <- "errors.studio_image_unavailable"
    }
  }
  list(id = element$id, revision = element$revision, type = kind,
       x = element$x, y = element$y, size = element$size,
       width = element$image_width, height = element$image_height,
       text_width = element$text_width, text_height = element$text_height,
       text = if (identical(kind, "text")) text else "",
       editable = identical(kind, "text") &&
         !grepl("\\{\\{|\\}\\}", element$text),
       src = asset, text_image = text_image,
       text_image_width = text_image_width,
       text_image_height = text_image_height,
       text_image_canvas_width = if (identical(kind, "text")) canvas_width else NULL,
       text_image_canvas_height = if (identical(kind, "text")) canvas_height else NULL,
       text_image_state = text_image_state,
       error_key = error_key,
       error = if (is.null(error_key)) NULL else
         translate_quipu(error_key, language),
       alignment = element$alignment, font = .resolve_image_font(element$font),
       font_source = element$font, color = element$color,
       bold = element$bold, italic = element$italic)
}

.studio_update_geometry <- function(action, element) {
  if (!is.list(action) || !is.list(element) ||
      !is.character(action$kind) || length(action$kind) != 1L ||
      !action$kind %in% c("move", "resize")) return(NULL)
  if (!is.null(action$base_revision) &&
      (!.design_scalar_number(action$base_revision, 0, 2147483646) ||
       action$base_revision != element$revision)) return(NULL)
  get_number <- function(key, minimum, maximum) {
    value <- action[[key]]
    if (!.design_scalar_number(value, minimum, maximum)) return(NULL)
    # Preserve editing precision; 0.5% rounding caused jumps in large layouts.
    round(as.numeric(value), 4L)
  }
  x <- get_number("x", 0, 100)
  y <- get_number("y", 0, 100)
  if (is.null(x) || is.null(y)) return(NULL)
  geometry <- list(x = x, y = y)
  if (identical(action$kind, "move")) return(geometry)
  if (identical(element$type, "image")) {
    width <- get_number("width", 1, 100)
    height <- get_number("height", 1, 100)
    if (is.null(width) || is.null(height)) return(NULL)
    return(c(geometry, list(image_width = width, image_height = height)))
  }
  if (identical(element$type, "text")) {
    width <- get_number("text_width", 0, 100)
    height <- get_number("text_height", 0, 100)
    if (is.null(width) || is.null(height)) return(NULL)
    return(c(geometry, list(text_width = width, text_height = height)))
  }
  size <- get_number("size", 6, 400)
  if (is.null(size)) return(NULL)
  c(geometry, list(size = size))
}

.studio_safe_formatting <- function(element, field, value) {
  if (!is.list(element) || !identical(element$type, "text") ||
      !is.character(field) || length(field) != 1L) return(NULL)
  if (identical(field, "size")) {
    if (!.design_scalar_number(value, 6, 400)) return(NULL)
    return(list(size = round(value, 2L)))
  }
  if (identical(field, "font")) {
    if (!is.character(value) || length(value) != 1L || is.na(value) ||
        !nzchar(trimws(value)) || nchar(value, type = "chars") > 160L) return(NULL)
    return(list(font = value))
  }
  if (identical(field, "alignment")) {
    if (!is.character(value) || length(value) != 1L || is.na(value) ||
        !value %in% c("left", "center", "right", "justify")) return(NULL)
    return(list(alignment = value))
  }
  if (field %in% c("bold", "italic")) {
    if (!is.logical(value) || length(value) != 1L || is.na(value)) return(NULL)
    return(stats::setNames(list(value), field))
  }
  if (identical(field, "color")) {
    if (!is.character(value) || length(value) != 1L || is.na(value) ||
        !grepl("^#[[:xdigit:]]{6}$", value)) return(NULL)
    return(list(color = value))
  }
  NULL
}

.studio_update_plain_text <- function(element, text) {
  if (!is.list(element) || !identical(element$type, "text") ||
      !is.character(element$text) || length(element$text) != 1L ||
      grepl("\\{\\{|\\}\\}", element$text) ||
      !is.character(text) || length(text) != 1L || is.na(text) ||
      nchar(text, type = "chars") > 5000L ||
      grepl("\\{\\{|\\}\\}", text)) return(NULL)
  gsub("\r\n?", "\n", text, perl = TRUE)
}
