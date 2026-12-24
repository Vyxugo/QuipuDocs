# Raster rendering uses the same center-based element geometry as the editor.

.resolve_image_font <- function(font) {
  font <- font %||% "serif"
  desktop <- .Platform$OS.type == "windows" ||
    identical(Sys.info()[["sysname"]], "Darwin")
  switch(tolower(font),
         serif = if (desktop) "Times New Roman" else "DejaVu Serif",
         sans = if (desktop) "Arial" else "DejaVu Sans",
         mono = if (desktop) "Courier New" else "DejaVu Sans Mono",
         font)
}

.format_image_offset <- function(x, y) {
  sprintf("%+d%+d", as.integer(round(x)), as.integer(round(y)))
}

.draw_certificate_image <- function(path, width, height, mode = "fit") {
  image <- magick::image_read(path)[1L]
  geometry <- sprintf("%dx%d", as.integer(width), as.integer(height))
  scaled <- magick::image_resize(
    image, paste0(geometry, if (identical(mode, "fill")) "^" else ""))
  magick::image_extent(scaled, geometry, gravity = "center", color = "none")
}

.draw_certificate_guide <- function(canvas, element, width, height,
                                    label, box_width = 0, box_height = 0) {
  box_width <- if (box_width > 0) box_width else max(95L, round(width * .11))
  box_height <- if (box_height > 0) box_height else max(48L, round(height * .07))
  box_width <- min(width, as.integer(box_width))
  box_height <- min(height, as.integer(box_height))
  layer <- magick::image_blank(box_width, box_height, color = "#F1F5F9E0")
  layer <- magick::image_border(layer, "#B4BCC8", "1x1")
  layer <- magick::image_annotate(layer, substr(label, 1L, 24L),
    gravity = "center", size = max(10L, min(19L, floor(box_width / 12))),
    color = "#475569", font = .resolve_image_font("sans"))
  magick::image_composite(canvas, layer, offset = .format_image_offset(
    element$x / 100 * width - box_width / 2,
    element$y / 100 * height - box_height / 2))
}

.certificate_text_line_height <- function(size) {
  max(1L, as.integer(ceiling(size * 1.15)))
}

# Measure actual glyph ink with the same font and ImageMagick engine used
# for final composition. A fixed character count cannot bound uppercase or
# bold titles and was allowing them to run outside their text boxes.
# `store` keeps measured words between rows of the same batch.
.certificate_text_measurer <- function(size, color, font, bold, italic,
                                       store = NULL) {
  resolved_font <- .resolve_image_font(font)
  row_height <- max(.certificate_text_line_height(size),
                    as.integer(ceiling(size * 1.8)))
  weight <- if (bold) 700 else 400
  style <- if (italic) "italic" else "normal"
  cache <- NULL
  if (!is.null(store)) {
    key <- paste("measure", format(size, digits = 15), color, resolved_font,
                 weight, style, sep = "\r")
    cache <- get0(key, envir = store, inherits = FALSE)
  }
  if (is.null(cache)) {
    cache <- new.env(parent = emptyenv(), hash = TRUE)
    if (!is.null(store)) assign(key, cache, envir = store)
  }
  function(word) {
    if (!nzchar(word)) return(0)
    if (exists(word, envir = cache, inherits = FALSE)) {
      return(get(word, envir = cache, inherits = FALSE))
    }
    # The measuring canvas must be wider than the word. Measuring on the
    # certificate canvas clipped long values and underestimated their width.
    chars <- nchar(word, type = "chars")
    sample_width <- max(32L, min(32768L,
      as.integer(ceiling(size * (2 * chars + 3)))))
    sample <- magick::image_blank(sample_width, row_height, color = "none")
    sample <- magick::image_annotate(sample, word, gravity = "west",
      size = size, color = color, font = resolved_font,
      weight = weight, style = style)
    measured <- as.numeric(magick::image_info(
      magick::image_trim(sample))$width[[1L]])
    assign(word, measured, envir = cache)
    measured
  }
}

# Wrap to measured glyph widths, not the approximate number of characters.
# Explicit line breaks are kept by the caller. Oversized individual words
# are split into characters only when the entire word cannot fit.
.certificate_wrap_text_line <- function(paragraph, limit, measure, gap) {
  if (!nzchar(trimws(paragraph))) return("")
  words <- strsplit(trimws(paragraph), "[[:space:]]+", perl = TRUE)[[1L]]
  result <- character()
  current <- ""
  current_width <- 0
  for (word in words) {
    pieces <- word
    if (measure(word) > limit) {
      pieces <- character()
      fragment <- ""
      characters <- strsplit(word, "", fixed = TRUE)[[1L]]
      for (character in characters) {
        candidate <- paste0(fragment, character)
        if (nzchar(fragment) && measure(candidate) > limit) {
          pieces <- c(pieces, fragment)
          fragment <- character
        } else {
          fragment <- candidate
        }
      }
      if (nzchar(fragment)) pieces <- c(pieces, fragment)
    }
    for (index in seq_along(pieces)) {
      piece <- pieces[[index]]
      separator <- if (nzchar(current) && index == 1L) " " else ""
      extra <- if (nzchar(separator)) gap else 0
      piece_width <- measure(piece)
      if (nzchar(current) &&
          current_width + extra + piece_width > limit) {
        result <- c(result, current)
        current <- piece
        current_width <- piece_width
      } else {
        current <- paste0(current, separator, piece)
        current_width <- current_width + extra + piece_width
      }
    }
  }
  c(result, current)
}

.certificate_natural_text_width <- function(paragraphs, measure, gap) {
  max(vapply(paragraphs, function(paragraph) {
    if (!nzchar(trimws(paragraph))) return(0)
    words <- strsplit(trimws(paragraph), "[[:space:]]+",
                      perl = TRUE)[[1L]]
    sum(vapply(words, measure, numeric(1))) +
      max(0L, length(words) - 1L) * gap
  }, numeric(1)))
}

.draw_justified_image_text <- function(lines, width, size, color, font,
                                       bold, italic, measure, padding, gap) {
  step <- .certificate_text_line_height(size)
  row_height <- max(step, as.integer(ceiling(size * 1.8)))
  canvas <- magick::image_blank(width,
    as.integer(step * (length(lines) - 1L) + row_height), color = "none")
  font <- .resolve_image_font(font)
  weight <- if (bold) 700 else 400
  style <- if (italic) "italic" else "normal"
  available <- max(1L, width - 2L * padding)
  for (index in seq_along(lines)) {
    line <- lines[[index]]
    words <- strsplit(trimws(line$text), "[[:space:]]+",
                      perl = TRUE)[[1L]]
    if (!length(words) || !nzchar(words[[1L]])) next
    # The final line of each paragraph is not justified. Render it as a
    # complete string so ImageMagick preserves the font's natural spaces.
    if (!line$justify || length(words) == 1L) {
      row <- magick::image_blank(max(1L, width - 2L * padding),
                                 row_height, color = "none")
      row <- magick::image_annotate(row, line$text, gravity = "west",
        size = size, color = color, font = font,
        weight = weight, style = style)
      canvas <- magick::image_composite(canvas, row, operator = "over",
        offset = .format_image_offset(padding, (index - 1L) * step))
      next
    }
    widths <- vapply(words, measure, numeric(1))
    word_gap <- gap
    if (line$justify && length(words) > 1L &&
        sum(widths) + gap * (length(words) - 1L) <= available) {
      word_gap <- (available - sum(widths)) / (length(words) - 1L)
    }
    row <- magick::image_blank(width, row_height, color = "none")
    offset <- padding
    for (word_index in seq_along(words)) {
      row <- magick::image_annotate(row, words[[word_index]],
        gravity = "west", location = .format_image_offset(offset, 0),
        size = size, color = color, font = font,
        weight = weight, style = style)
      offset <- offset + widths[[word_index]] + word_gap
    }
    canvas <- magick::image_composite(canvas, row, operator = "over",
      offset = .format_image_offset(0, (index - 1L) * step))
  }
  canvas
}

# Everything that changes the pixels of a text layer.
.certificate_text_key <- function(element, text, width, height) {
  paste(c("text_", sprintf("%02x", as.integer(serialize(
    list(text, element$size, element$color, element$font,
      element$bold, element$italic, element$alignment,
      element$text_width, element$text_height,
      if (element$text_width <= 0) element$x else NULL, width, height),
    NULL, version = 2L)))), collapse = "")
}

# Reuse identical text layers, with their own limit of 12 million pixels.
.certificate_cached_text_layer <- function(element, text, width, height,
                                           cache = NULL) {
  if (is.null(cache)) return(.certificate_text_layer(element, text, width, height))
  key <- .certificate_text_key(element, text, width, height)
  layer <- get0(key, envir = cache, inherits = FALSE)
  if (!is.null(layer)) return(layer)
  layer <- .certificate_text_layer(element, text, width, height, store = cache)
  info <- magick::image_info(layer)
  pixels <- as.double(info$width[[1L]]) * info$height[[1L]]
  used <- get0(".text_cached_pixels", envir = cache, ifnotfound = 0,
               inherits = FALSE)
  if (used + pixels <= 12e6) {
    assign(key, layer, envir = cache)
    assign(".text_cached_pixels", used + pixels, envir = cache)
  }
  layer
}

# The editor and the PDF export use this exact same text raster.
# With `size_only`, return its dimensions without drawing it.
.certificate_text_layer <- function(element, text, width, height,
                                    store = NULL, size_only = FALSE) {
  font_size <- max(6, element$size * width / 1000)
  line_height <- .certificate_text_line_height(font_size)
  row_height <- max(line_height, as.integer(ceiling(font_size * 1.8)))
  measure <- .certificate_text_measurer(font_size, element$color,
    element$font, element$bold, element$italic, store = store)
  gap <- max(1, font_size * .36)
  paragraphs <- strsplit(text, "\n", fixed = TRUE)[[1L]]
  if (!length(paragraphs)) paragraphs <- ""

  # An automatic box cannot cross the page edge. Fixed user-defined widths
  # remain unchanged; text must wrap inside them rather than be truncated.
  auto_limit <- max(2L, floor(width * max(.02,
    2 * min(element$x, 100 - element$x) / 100 - .02)))
  if (element$text_width > 0) {
    target_width <- max(2L, round(element$text_width / 100 * width))
  } else if (identical(element$alignment, "justify")) {
    target_width <- min(auto_limit, max(2L, round(.65 * width)))
  } else {
    natural_width <- .certificate_natural_text_width(paragraphs, measure, gap)
    # Include the padding and the metric reserve subtracted below; otherwise
    # large text would never fit on the line it was measured for.
    target_width <- min(auto_limit, max(2L, as.integer(ceiling(natural_width +
      font_size * .2 + max(2, font_size * .12) + 4L))))
  }
  padding <- min(max(2L, as.integer(ceiling(font_size * .1))),
                 max(0L, as.integer(floor((target_width - 2L) / 2))))
  inner_width <- max(1L, target_width - 2L * padding)
  # Leave a small metric reserve for antialiasing and side bearings.
  fit_width <- max(1, inner_width - max(2, font_size * .12))
  wrapped <- lapply(paragraphs, .certificate_wrap_text_line,
    limit = fit_width, measure = measure, gap = gap)
  lines <- unlist(wrapped, use.names = FALSE)
  if (!length(lines)) lines <- ""
  content_height <- as.integer((length(lines) - 1L) *
    line_height + row_height)
  target_height <- if (element$text_height > 0) {
    max(content_height, floor(element$text_height / 100 * height + 0.5))
  } else content_height
  target_height <- max(2L, as.integer(target_height))
  if (size_only) return(c(width = as.integer(target_width), height = target_height))

  if (identical(element$alignment, "justify")) {
    line_details <- do.call(c, lapply(wrapped, function(group) {
      lapply(seq_along(group), function(index) {
        list(text = group[[index]], justify = index < length(group))
      })
    }))
    content <- .draw_justified_image_text(line_details, target_width,
      font_size, element$color, element$font, element$bold, element$italic,
      measure, padding, gap)
  } else {
    content <- magick::image_blank(target_width, content_height,
                                   color = "none")
    gravity <- switch(element$alignment,
      left = "west", right = "east", center = "center", "center")
    for (index in seq_along(lines)) {
      if (!nzchar(lines[[index]])) next
      row <- magick::image_blank(inner_width, row_height, color = "none")
      row <- magick::image_annotate(row, lines[[index]], gravity = gravity,
        size = font_size, color = element$color,
        font = .resolve_image_font(element$font),
        weight = if (element$bold) 700 else 400,
        style = if (element$italic) "italic" else "normal")
      content <- magick::image_composite(content, row, operator = "over",
        offset = .format_image_offset(padding, (index - 1L) * line_height))
    }
  }
  box <- magick::image_blank(target_width, target_height, color = "none")
  magick::image_composite(box, content, operator = "over",
    offset = .format_image_offset(0, (target_height - content_height) / 2))
}

# Shared only within a batch, with a maximum of 12 million cached pixels.
# File metadata prevents stale reuse when an on-disk image changes.
.certificate_render_asset_key <- function(type, path, ...) {
  if (!is.character(path) || length(path) != 1L || is.na(path) ||
      !file.exists(path) || dir.exists(path)) return(NULL)
  metadata <- file.info(path)
  if (is.na(metadata$size[[1L]]) || is.na(metadata$mtime[[1L]])) return(NULL)
  identity <- list(type, normalizePath(path, mustWork = TRUE),
    as.double(metadata$size[[1L]]), as.double(metadata$mtime[[1L]]), ...)
  paste0("asset_", paste(sprintf("%02x", as.integer(serialize(
    identity, NULL, version = 2L))), collapse = ""))
}

.certificate_render_asset <- function(cache, key) {
  if (is.null(cache) || is.null(key) ||
      !exists(key, envir = cache, inherits = FALSE)) return(NULL)
  get(key, envir = cache, inherits = FALSE)
}

.certificate_store_render_asset <- function(cache, key, image) {
  if (is.null(cache) || is.null(key)) return(invisible(NULL))
  info <- magick::image_info(image)
  pixels <- as.double(info$width[[1L]]) * info$height[[1L]]
  used <- get0(".render_cached_pixels", envir = cache, ifnotfound = 0,
               inherits = FALSE)
  if (is.finite(pixels) && used + pixels <= 12e6) {
    assign(key, image, envir = cache)
    assign(".render_cached_pixels", used + pixels, envir = cache)
  }
  invisible(NULL)
}

.certificate_cached_image_layer <- function(path, width, height, mode,
                                            cache = NULL) {
  key <- if (is.null(cache)) NULL else
    .certificate_render_asset_key("image", path, width, height, mode)
  layer <- .certificate_render_asset(cache, key)
  if (!is.null(layer)) return(layer)
  layer <- .draw_certificate_image(path, width, height, mode)
  .certificate_store_render_asset(cache, key, layer)
  layer
}

# Certificate QR cache
.certificate_qr_image <- function(text, size, color, background, cache = NULL) {
  if (is.null(cache)) {
    return(generate_qr(text, size = size, color = color,
                       background = background))
  }
  key <- paste(as.character(serialize(
    list(text, size, color, background), NULL, version = 2L)),
    collapse = "")
  if (exists(key, envir = cache, inherits = FALSE)) {
    return(get(key, envir = cache, inherits = FALSE))
  }
  image <- generate_qr(text, size = size, color = color,
                       background = background)
  pixels <- get0(".qr_cached_pixels", envir = cache,
                 ifnotfound = 0, inherits = FALSE)
  # Cache memory limit
  if (pixels + as.double(size)^2 <= 8e6) {
    assign(key, image, envir = cache)
    assign(".qr_cached_pixels", pixels + as.double(size)^2, envir = cache)
  }
  image
}

#' Render a certificate as an image
#'
#' Renders the current Quipu certificate schema. Text alignment does not
#' affect the object position. Missing image or QR values are skipped unless
#' `preview` is set, in which case localized placeholders are displayed.
#'
#' @param background Path to the background image.
#' @param elements Certificate design elements.
#' @param values Named values for the selected data row.
#' @param output_width Optional output width in pixels.
#' @param image_cache_dir Optional private image-cache path.
#' @param allow_local_images Whether local image paths can be used.
#' @param preview Show placeholders for missing sources when TRUE.
#' @param language User-facing message language (`en` or `es`).
#' @param qr_cache Optional QR image cache shared within one batch.
#' @param render_cache Optional bounded graphics cache for a certificate batch.
#' @return A `magick-image` certificate.
#' @export
render_certificate <- function(background, elements, values = list(),
                               output_width = NULL, image_cache_dir = NULL,
                               allow_local_images = TRUE, preview = FALSE,
                               language = "en", qr_cache = NULL,
                               render_cache = NULL) {
  language <- .validate_quipu_language(language)
  if (!is.null(qr_cache) && !is.environment(qr_cache)) {
    abort_quipu("errors.design_invalid_element")
  }
  if (!is.null(render_cache) && !is.environment(render_cache)) {
    abort_quipu("errors.design_invalid_element")
  }
  elements <- .normalize_design_elements(elements)
  if (!is.list(values) ||
      (length(values) && (is.null(names(values)) || any(!nzchar(names(values)))))) {
    abort_quipu("errors.design_invalid_values")
  }
  background_key <- if (is.null(render_cache)) NULL else
    .certificate_render_asset_key("background", background, output_width)
  canvas <- .certificate_render_asset(render_cache, background_key)
  cached_background <- !is.null(canvas)
  if (!cached_background) {
    canvas <- tryCatch(magick::image_read(background)[1L],
                       error = function(error) NULL)
  }
  if (is.null(canvas)) abort_quipu("errors.design_invalid_background")
  if (!is.null(output_width)) {
    if (!.design_scalar_number(output_width, 1, 20000)) {
      abort_quipu("errors.design_invalid_number")
    }
    if (!cached_background) {
      canvas <- magick::image_scale(canvas, as.character(round(output_width)))
    }
  }
  dimensions <- magick::image_info(canvas)
  width <- dimensions$width[[1L]]
  height <- dimensions$height[[1L]]
  if (!is.finite(width * as.double(height)) ||
      width * as.double(height) > 160e6) abort_quipu("errors.design_pixel_limit")
  if (!cached_background) {
    .certificate_store_render_asset(render_cache, background_key, canvas)
  }
  references <- attr(values, "quipu_image_refs")
  unassigned <- attr(values, "quipu_preview_unassigned")
  if (is.null(unassigned)) {
    unassigned <- unique(unlist(lapply(elements, function(element)
      extract_text_fields(element$text)), use.names = FALSE))
    unassigned <- setdiff(unassigned, names(values))
  }
  cache <- image_cache_dir
  for (element in elements) {
    element <- .studio_media_render_element(element, values)
    fields <- extract_text_fields(element$text)
    display_values <- values
    for (field in fields) {
      current <- display_values[[field]]
      if (is.list(current) && identical(current$status, "ok") &&
          is.character(current$local_path)) {
        display_values[[field]] <- current$local_path
      } else if (isTRUE(preview) && field %in% unassigned &&
                 (is.null(current) || length(current) != 1L ||
                  is.na(current) || !nzchar(trimws(as.character(current))))) {
        display_values[[field]] <- paste0("{{", field, "}}")
      }
    }
    text <- fill_text_template(element$text, display_values)
    kind <- element$type
    if (identical(kind, "text")) {
      if (!nzchar(text)) next
      layer <- tryCatch(.certificate_cached_text_layer(element, text, width,
                                                       height, render_cache),
                        error = function(error) NULL)
      if (is.null(layer)) abort_quipu("errors.design_render_failed")
      info <- magick::image_info(layer)
      canvas <- magick::image_composite(canvas, layer,
        offset = .format_image_offset(element$x / 100 * width - info$width / 2,
                                      element$y / 100 * height - info$height / 2))
      next
    }
    has_reference <- identical(kind, "image") && length(fields) == 1L &&
      is.list(references) && !is.null(references[[fields[[1L]]]])
    if ((!nzchar(trimws(text)) && !has_reference) ||
        (length(fields) && any(fields %in% unassigned))) {
      if (preview) {
        label <- if (kind == "image") "messages.studio_missing_image" else
          "messages.studio_missing_qr"
        # The guide covers the same area that the finished object will use.
        side <- max(24L, as.integer(round(element$size * width / 1000)))
        canvas <- .draw_certificate_guide(canvas, element, width, height,
          translate_quipu(label, language),
          if (kind == "image") width * element$image_width / 100 else side,
          if (kind == "image") height * element$image_height / 100 else side)
      }
      next
    }
    if (identical(kind, "qr")) {
      side <- max(24L, as.integer(round(element$size * width / 1000)))
      qr <- tryCatch(.certificate_qr_image(text, side, element$color,
        if (element$qr_background == "transparent") "#FFFFFF00" else
          "#FFFFFF", qr_cache), error = function(error) NULL)
      if (is.null(qr)) {
        warn_quipu("errors.studio_qr_unavailable")
        next
      }
      canvas <- magick::image_composite(canvas, qr, offset = .format_image_offset(
        element$x / 100 * width - side / 2,
        element$y / 100 * height - side / 2))
      next
    }
    if (identical(kind, "image")) {
      if (length(fields) > 1L ||
          (length(fields) == 1L &&
           !identical(trimws(element$text), paste0("{{", fields[[1L]], "}}")))) {
        abort_quipu("errors.design_image_source")
      }
      if (is.null(cache)) {
        cache <- create_image_cache()
        on.exit(clear_image_cache(cache), add = TRUE)
      }
      reference <- if (length(fields) == 1L && is.list(references))
        references[[fields[[1L]]]] else NULL
      value <- if (length(fields) == 1L) values[[fields[[1L]]]] else text
      path <- tryCatch({
        candidate <- .word_image_path(value, reference, cache,
                                      allow_local_images = allow_local_images)
        .validate_word_image(candidate)
        candidate
      }, error = function(error) NULL)
      if (is.null(path)) {
        if (preview) {
          canvas <- .draw_certificate_guide(canvas, element, width, height,
            translate_quipu("messages.studio_missing_image", language))
          next
        }
        abort_quipu("errors.design_image_unavailable")
      }
      box_width <- max(2L, round(width * element$image_width / 100))
      box_height <- max(2L, round(height * element$image_height / 100))
      layer <- .certificate_cached_image_layer(
        path, box_width, box_height, element$image_fit, render_cache)
      canvas <- magick::image_composite(canvas, layer,
        offset = .format_image_offset(element$x / 100 * width - box_width / 2,
                                      element$y / 100 * height - box_height / 2))
    }
  }
  canvas
}

.validate_certificate_dpi <- function(dpi) {
  if (!.design_scalar_number(dpi, 72, 1200) || dpi != floor(dpi)) {
    abort_quipu("errors.design_invalid_dpi")
  }
  as.integer(dpi)
}

.certificate_pixel_dimensions <- function(background, dpi = 300) {
  dpi <- .validate_certificate_dpi(dpi)
  info <- tryCatch(magick::image_info(magick::image_read(background)[1L]),
                   error = function(error) NULL)
  if (is.null(info) || info$width[[1L]] < 1L || info$height[[1L]] < 1L) {
    abort_quipu("errors.design_invalid_background")
  }
  width <- info$width[[1L]]
  height <- info$height[[1L]]
  landscape <- width >= height
  max_width <- if (landscape) 297 / 25.4 else 210 / 25.4
  max_height <- if (landscape) 210 / 25.4 else 297 / 25.4
  factor <- min(max_width / width, max_height / height) * dpi
  output_width <- max(1L, round(width * factor))
  output_height <- max(1L, round(height * factor))
  if (!is.finite(output_width * as.double(output_height)) ||
      output_width * as.double(output_height) > 160e6) {
    abort_quipu("errors.design_pixel_limit")
  }
  c(width = output_width, height = output_height)
}

#' Save a certificate image as a one-page PDF
#'
#' Preserves aspect ratio on an ISO A4 page without DOCX conversion.
#'
#' @param image A `magick-image` object.
#' @param file Output PDF path.
#' @return The output file path, invisibly.
#' @export
convert_image_to_pdf <- function(image, file) {
  if (!is.character(file) || length(file) != 1L || is.na(file) ||
      !nzchar(file) || !dir.exists(dirname(file))) {
    abort_quipu("errors.design_invalid_output")
  }
  info <- tryCatch(magick::image_info(image), error = function(error) NULL)
  if (is.null(info) || nrow(info) != 1L ||
      info$width[[1L]] < 1L || info$height[[1L]] < 1L) {
    abort_quipu("errors.design_invalid_element")
  }
  landscape <- info$width[[1L]] >= info$height[[1L]]
  page_width <- if (landscape) 297 / 25.4 else 210 / 25.4
  page_height <- if (landscape) 210 / 25.4 else 297 / 25.4
  factor <- min(page_width / info$width[[1L]], page_height / info$height[[1L]])
  grDevices::pdf(file, width = page_width, height = page_height, title = "Quipu")
  on.exit(grDevices::dev.off(), add = TRUE)
  grid::grid.newpage()
  # `native` keeps the same 8-bit pixels without one string per pixel.
  grid::grid.raster(grDevices::as.raster(image, native = TRUE),
    width = grid::unit(info$width[[1L]] * factor, "inches"),
    height = grid::unit(info$height[[1L]] * factor, "inches"), interpolate = TRUE)
  invisible(file)
}
