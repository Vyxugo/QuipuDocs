# Certificate text preflight uses the SAME rasterizer, font metrics, geometry
# and selected DPI as the exported image. It never changes the user's design.
# Only text is inspected: image and QR placement remain untouched.
.certificate_layout_issues <- function(data, elements, background, dpi = 300L,
                                       row_indices = seq_len(nrow(data)),
                                       language = "en", progress = NULL) {
  .validate_columns(data)
  language <- .validate_quipu_language(language)
  elements <- .normalize_design_elements(elements)
  dimensions <- .certificate_pixel_dimensions(background, dpi)
  width <- dimensions[["width"]]
  height <- dimensions[["height"]]
  if (!is.numeric(row_indices) || length(row_indices) != nrow(data) ||
      anyNA(row_indices) || any(!is.finite(row_indices)) ||
      any(row_indices < 1 | row_indices != floor(row_indices))) {
    abort_quipu("errors.batch_invalid_row_indices")
  }
  if (!is.null(progress) && !is.function(progress)) {
    abort_quipu("errors.batch_invalid_progress")
  }
  text_elements <- which(vapply(elements, function(element)
    identical(element$type, "text"), logical(1)))
  empty <- data.frame(row = integer(), element_index = integer(),
    element_id = character(), field = character(), kind = character(),
    line_count = integer(), assigned_pct = numeric(), needed_pct = numeric(),
    can_widen = logical(), stringsAsFactors = FALSE)
  if (!length(text_elements) || !nrow(data)) return(empty)

  # Reuse dimensions for identical static texts, which occur on every row.
  # Only dimensions are cached, never rendered images or personal data.
  sizes <- new.env(parent = emptyenv(), hash = TRUE)
  records <- list()
  for (row in seq_len(nrow(data))) {
    values <- get_row_values(data, row, row_indices[[row]], language)
    for (index in text_elements) {
      element <- elements[[index]]
      display_values <- values
      for (field in extract_text_fields(element$text)) {
        current <- display_values[[field]]
        if (is.list(current) && identical(current$status, "ok") &&
            is.character(current$local_path)) {
          display_values[[field]] <- current$local_path
        }
      }
      text <- fill_text_template(element$text, display_values)
      if (!nzchar(text)) next
      key <- paste(sprintf("%02x", as.integer(serialize(
        list(text, element$size, element$color, element$font,
          element$bold, element$italic, element$alignment,
          element$text_width, element$text_height,
          if (element$text_width <= 0) element$x else NULL, width, height),
        NULL, version = 2L))), collapse = "")
      if (exists(key, envir = sizes, inherits = FALSE)) {
        size <- get(key, envir = sizes, inherits = FALSE)
      } else {
        layer <- .certificate_text_layer(element, text, width, height)
        info <- magick::image_info(layer)
        size <- c(width = info$width[[1L]], height = info$height[[1L]])
        assign(key, size, envir = sizes)
      }
      fields <- extract_text_fields(element$text)
      label <- if (length(fields)) paste0("{{", paste(fields, collapse = ", "), "}}")
        else paste0("#", index)
      add_issue <- function(kind, line_count = NA_integer_,
                            assigned_pct = NA_real_, needed_pct = NA_real_,
                            can_widen = FALSE) {
        records[[length(records) + 1L]] <<- data.frame(
          row = as.integer(row_indices[[row]]), element_index = as.integer(index),
          element_id = element$id, field = label, kind = kind,
          line_count = as.integer(line_count), assigned_pct = as.numeric(assigned_pct),
          needed_pct = as.numeric(needed_pct), can_widen = isTRUE(can_widen),
          stringsAsFactors = FALSE)
      }
      if (element$text_height > 0 &&
          size[["height"]] > floor(element$text_height / 100 * height + 0.5) + 1) {
        # When a fixed box overflows, the rasterizer expands its layer to
        # the exact content height. Recover its line count from the SAME
        # height formula; no second font measurement or rendering is needed.
        font_size <- max(6, element$size * width / 1000)
        line_step <- .certificate_text_line_height(font_size)
        first_row <- max(line_step, as.integer(ceiling(font_size * 1.8)))
        lines <- max(1L, as.integer(round(
          (size[["height"]] - first_row) / line_step)) + 1L)
        # Round UP to a tenth of a percent, so the suggested height never
        # understates the measured raster height.
        required <- ceiling(size[["height"]] / height * 1000) / 10
        add_issue("height", line_count = lines,
          assigned_pct = element$text_height, needed_pct = required,
          can_widen = element$text_width > 0 && lines > 1L)
      }
      # Use the compositor's rounded top-left offset, not approximate CSS
      # dimensions. A one-pixel allowance absorbs harmless edge rounding.
      left <- round(element$x / 100 * width - size[["width"]] / 2)
      top <- round(element$y / 100 * height - size[["height"]] / 2)
      if (left < -1 || top < -1 || left + size[["width"]] > width + 1 ||
          top + size[["height"]] > height + 1) {
        add_issue("page")
      }
    }
    if (is.function(progress)) progress(row, nrow(data))
  }
  if (!length(records)) return(empty)
  do.call(rbind, records)
}
