.ns_w <- c(w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main")

# A small archive can expand until it fills the disk or the memory.
.is_reasonable_archive <- function(inventory) {
  size <- sum(as.double(inventory$Length))
  nrow(inventory) <= 20000L && is.finite(size) && size <= 1e9
}

# Validate and unpack the OOXML archive without accepting unsafe member paths.
.unpack_docx <- function(file, directory) {
  if (!is.character(file) || length(file) != 1L || is.na(file) ||
      !nzchar(trimws(file)) || !file.exists(file) || dir.exists(file)) {
    abort_quipu("errors.docx_template_missing")
  }
  inventory <- tryCatch(utils::unzip(file, list = TRUE),
                        error = function(error) NULL)
  members <- as.character(inventory$Name)
  unsafe <- startsWith(members, "/") |
    grepl("^[[:alpha:]]:", members) |
    grepl("\\", members, fixed = TRUE) |
    grepl("(^|/)\\.\\.(/|$)", members)
  if (!length(members) || !"word/document.xml" %in% members ||
      any(unsafe) || !.is_reasonable_archive(inventory)) {
    abort_quipu("errors.docx_archive_invalid")
  }
  if (!dir.exists(directory) &&
      !dir.create(directory, recursive = TRUE, showWarnings = FALSE)) {
    abort_quipu("errors.docx_temporary_directory_failed")
  }
  extracted <- tryCatch({
    zip::unzip(file, exdir = directory)
    file.exists(file.path(directory, "word", "document.xml"))
  }, error = function(error) FALSE)
  if (!isTRUE(extracted)) abort_quipu("errors.docx_archive_invalid")
  invisible(directory)
}

# Validate a DOCX destination without changing or deleting its contents.
.validate_docx_output <- function(output) {
  if (!is.character(output) || length(output) != 1L || is.na(output) ||
      !nzchar(trimws(output)) || dir.exists(output) ||
      !grepl("\\.docx$", output, ignore.case = TRUE)) {
    abort_quipu("errors.docx_output_invalid")
  }
  invisible(output)
}

.list_docx_text_parts <- function(dir) {
  p <- c(file.path(dir, "word", "document.xml"),
         list.files(file.path(dir, "word"), pattern = "^(header|footer|footnotes|endnotes)[0-9]*\\.xml$",
                    full.names = TRUE))
  p[file.exists(p)]
}

.extract_paragraph_text <- function(xml) {
  ps <- xml2::xml_find_all(xml, "//w:p", .ns_w)
  vapply(ps, function(p) paste(xml2::xml_text(xml2::xml_find_all(p, ".//w:t", .ns_w)), collapse = ""), character(1))
}

#' List the fields in a Word template
#'
#' Extracts and normalizes `{{field}}` placeholders from document text,
#' headers, footers, footnotes, and endnotes.
#'
#' @param template Path to an existing `.docx` file.
#' @return A character vector of normalized field names.
#' @export
#' @examples
#' template <- file.path(quipu_examples(), "invitation_letter.docx")
#' get_template_fields(template)
get_template_fields <- function(template) {
  tmp <- tempfile("quipu_"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE))
  .unpack_docx(template, tmp)
  .docx_fields_from_directory(tmp)
}

# Read placeholders from an already-extracted DOCX, without unpacking again.
.docx_fields_from_directory <- function(directory) {
  text <- unlist(lapply(.list_docx_text_parts(directory), function(file) {
    .extract_paragraph_text(xml2::read_xml(file))
  }), use.names = FALSE)
  extract_text_fields(text)
}

.replace_in_paragraph <- function(p, locate_field, get_value) {
  tn <- xml2::xml_find_all(p, ".//w:t", .ns_w)
  if (!length(tn)) return(invisible(0L))
  texts <- xml2::xml_text(tn)
  complete <- paste(texts, collapse = "")
  loc <- locate_field(complete)
  if (!length(loc$start)) return(invisible(0L))
  chars <- strsplit(complete, "")[[1]]
  node_index <- rep(seq_along(texts), nchar(texts))
  output <- as.list(chars)
  for (k in seq_along(loc$start)) {
    s <- loc$start[k]; e <- s + loc$length[k] - 1
    value <- get_value(substr(complete, s, e))
    for (q in s:e) output[[q]] <- ""
    output[[s]] <- value
  }
  new_values <- vapply(seq_along(texts), function(i) paste(unlist(output[node_index == i]), collapse = ""), character(1))
  for (i in seq_along(tn)) {
    if (identical(new_values[i], texts[i])) next
    parts <- strsplit(new_values[i], "\r?\n")[[1]]
    if (!length(parts)) parts <- ""
    if (grepl("\n$", new_values[i])) parts <- c(parts, "")
    xml2::xml_set_text(tn[[i]], parts[1])
    xml2::xml_set_attr(tn[[i]], "xml:space", "preserve")
    if (length(parts) > 1) {
      anchor <- tn[[i]]
      for (part in parts[-1]) {
        br <- xml2::xml_add_sibling(anchor, "w:br", .where = "after")
        anchor <- xml2::xml_add_sibling(br, "w:t", part, .where = "after")
        xml2::xml_set_attr(anchor, "xml:space", "preserve")
      }
    }
  }
  invisible(length(loc$start))
}

.without_location <- function() list(start = integer(), length = integer())

.replace_paragraph <- function(p, values, qr = list(), image = list(),
                                 preserve_unassigned = character()) {
  .replace_in_paragraph(p,
                         locate_field = function(txt) {
                           if (!grepl("{{", txt, fixed = TRUE)) return(.without_location())
                           m <- gregexpr(.field_pattern, txt, perl = TRUE)[[1]]
                           if (m[1] == -1) return(.without_location())
                           list(start = as.integer(m), length = attr(m, "match.length"))
                         },
                         get_value = function(field) {
                           key <- normalize_field_name(sub(.field_pattern, "\\1", field, perl = TRUE))
                           if (key %in% preserve_unassigned) return(field)
                           if (!is.null(qr[[key]])) return(paste0("@@QPQR", qr[[key]], "@@"))
                           if (!is.null(image[[key]])) return(paste0("@@QPIM", image[[key]], "@@"))
                           value <- values[[key]]
                           if (is.null(value) || length(value) != 1L || is.na(value)) "" else as.character(value)
                         })
}

#' Edit placeholders in a Word template
#'
#' Creates an edited copy of a DOCX template. Field names are normalized.
#' The `add` list uses `search` and `field`, for example
#' `list(search = "Place:", field = "city")`.
#'
#' @param template Path to an existing `.docx` template.
#' @param output Destination `.docx` path.
#' @param rename Named character vector of old field names and replacement names.
#' @param remove Character vector of field names to remove.
#' @param add Optional list containing `search` and `field`.
#' @return A list with `output` and `changes`.
#' @export
edit_docx_fields <- function(template, output, rename = NULL, remove = NULL, add = NULL) {
  .validate_docx_output(output)
  if (!is.null(rename) &&
      (!is.character(rename) || is.null(names(rename)) ||
       anyNA(rename) || anyNA(names(rename)))) {
    abort_quipu("errors.docx_edit_invalid_rename")
  }
  if (!is.null(add) && (!is.list(add) || !is.character(add$search) ||
      length(add$search) != 1L || is.na(add$search) ||
      !is.character(add$field) || length(add$field) != 1L ||
      is.na(add$field))) {
    abort_quipu("errors.docx_add_field_invalid")
  }
  renames <- if (length(rename)) stats::setNames(normalize_field_name(rename), normalize_field_name(names(rename))) else character()
  removes <- normalize_field_name(remove %||% character())
  if (!is.null(add)) {
    if (!nzchar(add$search %||% "") || !nzchar(normalize_field_name(add$field %||% "")))
      abort_quipu("errors.docx_add_field_invalid")
    new_field <- paste0("{{", normalize_field_name(add$field), "}}")
  }
  tmp <- tempfile("quipu_"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE))
  .unpack_docx(template, tmp)
  changes <- 0L
  get_key <- function(field) normalize_field_name(sub(.field_pattern, "\\1", field, perl = TRUE))
  locate_fields <- function(txt, keys) {
    if (!grepl("{{", txt, fixed = TRUE)) return(.without_location())
    m <- gregexpr(.field_pattern, txt, perl = TRUE)[[1]]
    if (m[1] == -1) return(.without_location())
    start <- as.integer(m); length <- attr(m, "match.length")
    ok <- vapply(seq_along(start), function(k) get_key(substr(txt, start[k], start[k] + length[k] - 1)) %in% keys, logical(1))
    list(start = start[ok], length = length[ok])
  }
  for (f in .list_docx_text_parts(tmp)) {
    xml <- xml2::read_xml(f)
    for (p in xml2::xml_find_all(xml, "//w:p", .ns_w)) {
      if (length(renames)) changes <- changes + .replace_in_paragraph(p, function(t) locate_fields(t, names(renames)),
                                                                   function(field) paste0("{{", renames[[get_key(field)]], "}}"))
      if (length(removes)) changes <- changes + .replace_in_paragraph(p, function(t) locate_fields(t, removes), function(field) "")
      if (!is.null(add)) changes <- changes + .replace_in_paragraph(p,
                                                                         function(t) { m <- gregexpr(add$search, t, fixed = TRUE)[[1]]
                                                                         if (m[1] == -1) .without_location() else list(start = as.integer(m), length = attr(m, "match.length")) },
                                                                         function(field) new_field)
    }
    xml2::write_xml(xml, f)
  }
  dir.create(dirname(output), showWarnings = FALSE, recursive = TRUE)
  output <- file.path(normalizePath(dirname(output), mustWork = TRUE), basename(output))
  if (file.exists(output)) file.remove(output)
  files <- list.files(tmp, recursive = TRUE, all.files = TRUE, include.dirs = FALSE)
  files <- c("[Content_Types].xml", setdiff(files, "[Content_Types].xml"))
  zip::zip(output, files = files, root = tmp, mode = "mirror")
  list(output = output, changes = as.integer(changes))
}


#' Fill a Word document template
#'
#' Replaces text fields and inserts generated QR codes and supported images
#' in DOCX document parts. Preserves original Word shape geometry and uses
#' per-part OOXML image relationships. Embedded Excel cell images are resolved
#' through `quipu_image_refs` metadata supplied by earlier Quipu modules.
#'
#' @param template Existing Word `.docx` template.
#' @param values Named list of field values for one document.
#' @param output Destination `.docx` path.
#' @param qr_size_cm Default inline QR side length in centimeters.
#' @param qr_background QR background, `"white"` or `"transparent"`.
#' @param qr_color Hexadecimal foreground color for QR modules.
#' @param qr_border QR shape outline behavior: `"match"`, `"template"`, `"none"`.
#' @param render_as Optional named list/vector of field rendering types.
#' @param image_fit Default image fitting mode: `"fit"` or `"fill"`.
#' @param image_width_cm Default width of inline images in centimeters.
#' @param image_height_cm Optional maximum inline height in centimeters.
#' @param image_options Optional named per-field Word image options.
#' @param image_cache_dir Optional validated Quipu image cache directory.
#' @param allow_local_images Whether direct local image paths are accepted.
#' @param preserve_unassigned Character vector of fields left as placeholders.
#' @return Invisibly returns the output DOCX path.
#' @export
fill_docx_template <- function(template, values, output, qr_size_cm = 3,
                          qr_background = "white", qr_color = "#000000",
                          qr_border = "match", render_as = NULL,
                          image_fit = "fit", image_width_cm = 5,
                          image_height_cm = NULL, image_options = NULL,
                          image_cache_dir = NULL, allow_local_images = TRUE,
                          preserve_unassigned = character()) {
  .fill_docx_template_impl(
    template, values, output, qr_size_cm = qr_size_cm,
    qr_background = qr_background, qr_color = qr_color,
    qr_border = qr_border, render_as = render_as,
    image_fit = image_fit, image_width_cm = image_width_cm,
    image_height_cm = image_height_cm, image_options = image_options,
    image_cache_dir = image_cache_dir,
    allow_local_images = allow_local_images,
    preserve_unassigned = preserve_unassigned
  )
}

# Batch calls provide fields discovered once from the original template.
# Single-document calls scan the already-unpacked private directory.
.fill_docx_template_impl <- function(template, values, output, qr_size_cm = 3,
                          qr_background = "white", qr_color = "#000000",
                          qr_border = "match", render_as = NULL,
                          image_fit = "fit", image_width_cm = 5,
                          image_height_cm = NULL, image_options = NULL,
                          image_cache_dir = NULL, allow_local_images = TRUE,
                          preserve_unassigned = character(),
                          docx_fields = NULL) {
  .validate_docx_output(output)
  if (is.null(names(values)) || anyNA(names(values)) ||
      any(!nzchar(trimws(names(values)))) ||
      anyDuplicated(normalize_field_name(names(values)))) {
    abort_quipu("errors.docx_values_unnamed")
  }
  preserve_unassigned <- normalize_field_name(preserve_unassigned)
  if (!is.character(image_fit) || length(image_fit) != 1L ||
      is.na(image_fit) || !image_fit %in% c("fit", "fill")) {
    abort_quipu("errors.docx_default_image_fit_invalid")
  }
  image_width_cm <- .validate_word_dimensions(image_width_cm, "image_width_cm")
  if (!is.null(image_height_cm))
    image_height_cm <- .validate_word_dimensions(image_height_cm, "image_height_cm")
  if (!is.character(qr_background) || length(qr_background) != 1L ||
      is.na(qr_background) || !qr_background %in% c("white", "transparent")) {
    abort_quipu("errors.docx_qr_background_invalid")
  }
  if (!is.character(qr_border) || length(qr_border) != 1L ||
      is.na(qr_border) || !qr_border %in% c("match", "template", "none")) {
    abort_quipu("errors.docx_qr_border_invalid")
  }
  if (length(qr_color) != 1L || is.na(qr_color) ||
      !is.character(qr_color) || !grepl("^#[[:xdigit:]]{6}$", qr_color)) {
    abort_quipu("errors.docx_invalid_qr_color")
  }
  # Protect scan contrast on the standard white QR background.
  channels <- as.numeric(grDevices::col2rgb(qr_color)[, 1L]) / 255
  linear_channels <- ifelse(channels <= 0.04045, channels / 12.92,
                     ((channels + 0.055) / 1.055)^2.4)
  luminance <- sum(linear_channels * c(0.2126, 0.7152, 0.0722))
  if (identical(qr_background, "white") && 1.05 / (luminance + 0.05) < 4.5) {
    abort_quipu("errors.docx_qr_low_contrast")
  }
  if (!is.numeric(qr_size_cm) || length(qr_size_cm) != 1L ||
      is.na(qr_size_cm) || !is.finite(qr_size_cm) ||
      qr_size_cm < 0.2 || qr_size_cm > 35) {
    abort_quipu("errors.docx_qr_size_invalid")
  }
  image_refs <- attr(values, "quipu_image_refs")
  values <- as.list(values)
  names(values) <- normalize_field_name(names(values))
  if (!is.null(image_refs)) attr(values, "quipu_image_refs") <- image_refs
  tmp <- tempfile("quipu_")
  dir.create(tmp)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  .unpack_docx(template, tmp)
  if (is.null(docx_fields)) {
    docx_fields <- .docx_fields_from_directory(tmp)
  }
  types <- .resolve_field_render_types(unique(c(names(values), docx_fields)), render_as)
  image_fields <- intersect(docx_fields, names(types)[types == "image"])
  qr_fields <- names(types)[types == "qr"]

  # Generate each distinct QR field only once for this document.
  qr <- .prepare_qr_images(tmp, values, background = qr_background, color = qr_color,
                             qr_fields = qr_fields)
  if (length(image_fields)) {
    owned <- is.null(image_cache_dir)
    if (owned) {
      image_cache_dir <- create_image_cache()
      on.exit(clear_image_cache(image_cache_dir), add = TRUE)
    } else .validate_image_cache(image_cache_dir)
    images <- .prepare_word_images(values, image_fields, image_cache_dir, allow_local_images)
    image_state <- new.env(parent = emptyenv())
    image_state$dir <- tmp
    image_state$images <- images
    image_state$options <- image_options
    image_state$fit <- image_fit
    image_state$width_cm <- image_width_cm
    image_state$max_height_cm <- image_height_cm
    image_state$page <- .word_page_limits(tmp)
    image_state$dimensions <- lapply(images, function(path)
      .detect_image_dimensions(path, .image_signature_type(path)))
    image_state$number <- 0L
    image_markers <- .new_image_markers(images)
  } else {
    image_state <- NULL
    image_markers <- list()
  }
  used <- integer()
  render_values <- values
  render_values[c(qr_fields, image_fields)] <- ""
  parts <- .list_docx_text_parts(tmp)

  for (f in parts) {
    xml <- xml2::read_xml(f)
    # A relationship Id belongs to a DOCX part, never to the whole ZIP.
    relationships <- .qr_relationship_ids(tmp, f, qr)
    for (p in xml2::xml_find_all(xml, "//w:p", .ns_w)) {
      .replace_paragraph(p, render_values, .qr_indexes(qr), image_markers,
                           preserve_unassigned = preserve_unassigned)
    }

    # Drawn Word shapes use the shape dimensions. Other placeholders retain
    # the inline insertion controlled by qr_size_cm.
    counter <- .drawing_count(xml)
    shape_indexes <- .insert_qr_shapes(xml, relationships, counter, background = qr_background,
                                   border = qr_border)
    inline <- .insert_inline_qr(xml, relationships,
                                 round(qr_size_cm * 360000), counter)
    if (!is.null(image_state)) {
      .insert_images_in_shapes(xml, image_state, f)
      .insert_inline_images(xml, image_state, f, counter = counter)
    }
    indexes <- unique(c(shape_indexes, inline))
    if (length(indexes)) {
      .register_qr_part(tmp, f, qr, relationships, indexes)
      used <- unique(c(used, indexes))
    }
    xml2::write_xml(xml, f)
  }

  # QR values without any placeholder do not become unused media files.
  all_indexes <- seq_along(qr)
  for (i in setdiff(all_indexes, used)) {
    unlink(file.path(tmp, "word", "media", qr[[i]]$file))
  }
  if (length(used) || (!is.null(image_state) && image_state$number > 0L))
    .register_png_content_type(tmp)

  dir.create(dirname(output), showWarnings = FALSE, recursive = TRUE)
  output <- file.path(normalizePath(dirname(output), mustWork = TRUE), basename(output))
  if (file.exists(output)) file.remove(output)
  files <- list.files(tmp, recursive = TRUE, all.files = TRUE, include.dirs = FALSE)
  files <- c("[Content_Types].xml", setdiff(files, "[Content_Types].xml"))
  zip::zip(output, files = files, root = tmp, mode = "mirror")
  invisible(output)
}
