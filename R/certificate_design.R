# Certificate elements use percentage coordinates relative to the background.
# The (x, y) anchor is ALWAYS the center of the object's box, regardless of
# text alignment. Text alignment changes content inside its box, never its
# position. Revision numbers reject edits based on obsolete browser state.

.design_scalar_number <- function(value, minimum, maximum) {
  is.numeric(value) && length(value) == 1L && !is.na(value) &&
    is.finite(value) && value >= minimum && value <= maximum
}

.new_design_element_id <- function() {
  paste0("element_", basename(tempfile(pattern = "q_")))
}

.is_valid_design_element_id <- function(id) {
  is.character(id) && length(id) == 1L && !is.na(id) &&
    grepl("^[A-Za-z][A-Za-z0-9_-]{0,79}$", id)
}

#' Create a certificate element
#'
#' Coordinates are percentages of the certificate background. The position
#' identifies the center of the object's box; alignment affects only text
#' inside the box. Only the current Quipu object schema is accepted.
#'
#' @param text Text or a `{{field}}` marker.
#' @param x,y Position of the box center, from 0 to 100 percent.
#' @param size Text size or QR size, relative to a 1000-pixel-wide canvas.
#' @param color Hexadecimal color using six digits.
#' @param alignment Text alignment within the box.
#' @param font Font family or installed font name.
#' @param bold,italic Text styling flags.
#' @param text_width,text_height Text box dimensions in percent; zero is auto.
#' @param type Element type: `text`, `qr`, or `image`.
#' @param image_width,image_height Image box dimensions in percent.
#' @param image_fit `fit` preserves the full image; `fill` crops it.
#' @param qr_background QR background color mode.
#' @param source_column Optional column assigned to this image or QR object.
#' @param id Stable element identifier; generated when omitted.
#' @return A certificate element with its own revision number.
#' @export
new_certificate_element <- function(text, x = 50, y = 50, size = 24,
                                    color = "#000000",
                                    alignment = "center", font = "serif",
                                    bold = FALSE, italic = FALSE,
                                    text_width = 0, type = "text",
                                    image_width = 20, image_height = 25,
                                    image_fit = "fit",
                                    qr_background = "white", id = NULL,
                                    text_height = 0, source_column = NULL) {
  if (!is.character(text) || length(text) != 1L || is.na(text) ||
      nchar(text, type = "chars") > 50000L) {
    abort_quipu("errors.design_invalid_text")
  }
  if (is.null(id)) id <- .new_design_element_id()
  if (!.is_valid_design_element_id(id)) {
    abort_quipu("errors.design_invalid_id")
  }
  if (!is.character(type) || length(type) != 1L || is.na(type) ||
      !type %in% c("text", "qr", "image")) {
    abort_quipu("errors.design_invalid_type")
  }
  if (!is.character(alignment) || length(alignment) != 1L ||
      is.na(alignment) || !alignment %in% c("left", "center", "right", "justify")) {
    abort_quipu("errors.design_invalid_alignment")
  }
  if (!is.character(font) || length(font) != 1L || is.na(font) ||
      !nzchar(trimws(font)) || nchar(font, type = "chars") > 160L) {
    abort_quipu("errors.design_invalid_font")
  }
  if (!is.character(color) || length(color) != 1L || is.na(color) ||
      !grepl("^#[[:xdigit:]]{6}$", color)) {
    abort_quipu("errors.design_invalid_color")
  }
  numbers <- list(
    list(x, 0, 100), list(y, 0, 100), list(size, 6, 400),
    list(text_width, 0, 100), list(text_height, 0, 100),
    list(image_width, 1, 100), list(image_height, 1, 100)
  )
  if (!all(vapply(numbers, function(item) do.call(.design_scalar_number, item),
                  logical(1)))) {
    abort_quipu("errors.design_invalid_number")
  }
  if (!is.logical(bold) || length(bold) != 1L || is.na(bold) ||
      !is.logical(italic) || length(italic) != 1L || is.na(italic)) {
    abort_quipu("errors.design_invalid_element")
  }
  if (!is.character(image_fit) || length(image_fit) != 1L ||
      !image_fit %in% c("fit", "fill") ||
      !is.character(qr_background) || length(qr_background) != 1L ||
      !qr_background %in% c("white", "transparent")) {
    abort_quipu("errors.design_invalid_element")
  }
  if (!is.null(source_column) &&
      (!is.character(source_column) || length(source_column) != 1L ||
       is.na(source_column) || !nzchar(source_column) ||
       nchar(source_column, type = "chars") > 255L ||
       !type %in% c("image", "qr"))) {
    abort_quipu("errors.design_invalid_element")
  }
  list(id = id, revision = 0L, type = type, text = text,
       x = as.numeric(x), y = as.numeric(y), size = as.numeric(size),
       color = color, alignment = alignment, font = font,
       bold = bold, italic = italic,
       text_width = as.numeric(text_width), text_height = as.numeric(text_height),
       image_width = as.numeric(image_width), image_height = as.numeric(image_height),
       image_fit = image_fit, qr_background = qr_background,
       source_column = source_column)
}

.parse_design_element <- function(element) {
  if (!is.list(element) || is.null(names(element)) ||
      anyDuplicated(names(element))) {
    abort_quipu("errors.design_invalid_element")
  }
  allowed <- names(formals(new_certificate_element))
  required <- c("text", "type", "id")
  if (!all(required %in% names(element)) ||
      any(!names(element) %in% c(allowed, "revision"))) {
    abort_quipu("errors.design_invalid_element")
  }
  fresh <- do.call(new_certificate_element, element[intersect(allowed, names(element))])
  revision <- element$revision %||% 0L
  if (!.design_scalar_number(revision, 0, 2147483646) ||
      revision != floor(revision)) abort_quipu("errors.design_invalid_element")
  fresh$revision <- as.integer(revision)
  fresh
}

.normalize_design_elements <- function(elements) {
  if (!is.list(elements)) abort_quipu("errors.design_invalid_elements")
  normalized <- lapply(elements, .parse_design_element)
  ids <- vapply(normalized, `[[`, character(1), "id")
  if (anyDuplicated(ids)) abort_quipu("errors.design_duplicate_id")
  unname(normalized)
}

.find_design_element_index <- function(elements, id) {
  if (!.is_valid_design_element_id(id)) return(NULL)
  matched <- which(vapply(elements, function(item) identical(item$id, id), logical(1)))
  if (length(matched) != 1L) return(NULL)
  matched[[1L]]
}

.update_design_element <- function(elements, id, changes,
                                   expected_revision = NULL) {
  index <- .find_design_element_index(elements, id)
  if (is.null(index)) abort_quipu("errors.design_element_not_found")
  original <- elements[[index]]
  if (!is.null(expected_revision) &&
      (!.design_scalar_number(expected_revision, 0, 2147483646) ||
       expected_revision != original$revision)) {
    abort_quipu("errors.design_conflict")
  }
  allowed <- setdiff(names(formals(new_certificate_element)), "id")
  if (!is.list(changes) || !length(changes) || is.null(names(changes)) ||
      any(!nzchar(names(changes))) || anyDuplicated(names(changes)) ||
      any(!names(changes) %in% allowed)) {
    abort_quipu("errors.design_invalid_change")
  }
  values <- original
  values[names(changes)] <- changes
  updated <- .parse_design_element(values)
  if (isTRUE(all.equal(original, updated))) return(elements)
  if (original$revision >= 2147483646L) abort_quipu("errors.design_conflict")
  updated$revision <- original$revision + 1L
  elements[[index]] <- updated
  elements
}

.duplicate_design_element <- function(elements, id, new_id = NULL) {
  index <- .find_design_element_index(elements, id)
  if (is.null(index)) abort_quipu("errors.design_element_not_found")
  copy <- elements[[index]]
  if (!is.null(new_id)) {
    if (!.is_valid_design_element_id(new_id) ||
        !is.null(.find_design_element_index(elements, new_id))) {
      abort_quipu("errors.design_invalid_id")
    }
    copy$id <- new_id
  } else {
    copy$id <- .new_design_element_id()
    while (!is.null(.find_design_element_index(elements, copy$id))) {
      copy$id <- .new_design_element_id()
    }
  }
  copy$revision <- 0L
  copy$x <- min(100, copy$x + 2)
  copy$y <- min(100, copy$y + 2)
  append(elements, list(copy), after = index)
}

.remove_design_element <- function(elements, id) {
  index <- .find_design_element_index(elements, id)
  if (is.null(index)) abort_quipu("errors.design_element_not_found")
  elements[-index]
}

#' Save a certificate design
#'
#' Saves the Quipu design schema (version 3). The background is referenced by
#' its filename; the exported image is not embedded in the JSON document.
#'
#' @param elements Certificate elements created by `new_certificate_element()`.
#' @param file Destination JSON path.
#' @param background Optional background image filename.
#' @return The destination path, invisibly.
#' @export
save_design <- function(elements, file, background = "") {
  if (!is.character(file) || length(file) != 1L || is.na(file) ||
      !nzchar(file) || !dir.exists(dirname(file))) {
    abort_quipu("errors.design_invalid_path")
  }
  if (!is.character(background) || length(background) != 1L || is.na(background)) {
    abort_quipu("errors.design_invalid_element")
  }
  normalized <- .normalize_design_elements(elements)
  path <- tempfile(".quipu_design_", tmpdir = dirname(file), fileext = ".json")
  on.exit(unlink(path), add = TRUE)
  result <- tryCatch({
    jsonlite::write_json(list(schema = "quipu_certificate_design", version = 3L,
                              background = basename(background), elements = normalized),
                         path, auto_unbox = TRUE, pretty = TRUE, null = "null")
    if (!file.rename(path, file)) {
      if (!file.copy(path, file, overwrite = TRUE)) stop("file copy failed")
    }
    TRUE
  }, error = function(error) FALSE)
  if (!result) abort_quipu("errors.design_write_failed")
  invisible(file)
}

#' Read a certificate design
#'
#' Reads only the new Quipu version 3 format; previous-generation formats are
#' intentionally not supported.
#'
#' @param file Input JSON path.
#' @return A list of validated certificate elements.
#' @export
read_design <- function(file) {
  if (!is.character(file) || length(file) != 1L || is.na(file) ||
      !file.exists(file)) abort_quipu("errors.design_invalid_path")
  result <- tryCatch({
    design <- jsonlite::read_json(file, simplifyVector = FALSE)
    if (!is.list(design) || !identical(design$schema, "quipu_certificate_design") ||
        !identical(as.numeric(design$version), 3) || !is.list(design$elements)) {
      abort_quipu("errors.design_invalid_file")
    }
    .normalize_design_elements(design$elements)
  }, quipu_error = function(error) stop(error),
     error = function(error) abort_quipu("errors.design_invalid_file"))
  result
}
