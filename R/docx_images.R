# Word images use per-part OOXML relationships and a private image cache.
# Image resources are retrieved on demand and kept out of user-visible HTML.

.marca_imagen <- "@@QPIM([0-9]+)@@"

.validate_word_dimensions <- function(x, field) {
  if (!is.numeric(x) || length(x) != 1L || is.na(x) ||
      !is.finite(x) || x < 0.2 || x > 100)
    abort_quipu("errors.docx_image_size_invalid", field)
  as.numeric(x)
}

.normalize_word_image_options <- function(image_options, field, default = "fit") {
  mode <- default
  if (!is.null(image_options) && !is.null(image_options[[field]])) {
    option <- image_options[[field]]
    mode <- if (is.list(option)) option$fit %||% default else option
  }
  if (!is.character(mode) || length(mode) != 1L || is.na(mode) ||
      !mode %in% c("fit", "fill"))
    abort_quipu("errors.docx_image_fit_invalid", field)
  mode
}

# A border option belongs to the IMAGE marker, not to a shared source column.
# Never mutate decorative shapes or fixed pictures.
.preserve_word_image_border <- function(state, index) {
  if (is.na(index) || index < 1L || index > length(state$images))
    abort_quipu("errors.docx_image_marker_invalid")
  field <- names(state$images)[[index]]
  option <- if (is.list(state$options)) state$options[[field]] else NULL
  value <- if (is.list(option)) option$preserve_shape_border else NULL
  if (is.null(value)) return(FALSE)
  if (!is.logical(value) || length(value) != 1L || is.na(value))
    abort_quipu("errors.docx_image_border_invalid", field)
  isTRUE(value)
}

# Word stores some drawing text twice inside mc:AlternateContent: once in the
# modern Choice representation and once in the legacy Fallback. Select a single
# visible branch for inspection only; never edit the original template parts.
.select_word_xml_branches <- function(xml) {
  alternatives <- xml2::xml_find_all(xml, "//*[local-name()='AlternateContent']")
  for (alternative in rev(as.list(alternatives))) {
    branches <- xml2::xml_children(alternative)
    if (length(branches) < 2L) next
    names <- vapply(branches, xml2::xml_name, character(1))
    has_text <- vapply(branches, function(branch)
      length(xml2::xml_find_all(branch, ".//w:t", .ns_qr)) > 0L,
      logical(1))
    choice <- which(grepl("(^|:)Choice$", names))
    fallback <- which(grepl("(^|:)Fallback$", names))
    preferred <- choice[has_text[choice]]
    if (length(preferred)) {
      selected <- preferred[[1L]]
    } else if (length(fallback) && any(has_text[fallback])) {
      selected <- fallback[which(has_text[fallback])[[1L]]]
    } else if (length(choice)) {
      selected <- choice[[1L]]
    } else if (length(fallback)) {
      selected <- fallback[[1L]]
    } else {
      next
    }
    xml2::xml_remove(branches[-selected])
  }
  xml
}

# Detect whether fields occur inside modern Word shapes, outside shapes, or both.
# Inspect paragraph text rather than assuming a field name encodes placement.
.find_word_field_locations <- function(template) {
  directory <- tempfile("quipu_field_context_")
  dir.create(directory)
  on.exit(unlink(directory, recursive = TRUE), add = TRUE)
  .unpack_docx(template, directory)
  result <- list()
  for (part in .list_docx_text_parts(directory)) {
    xml <- .select_word_xml_branches(xml2::read_xml(part))
    for (paragraph in xml2::xml_find_all(xml, "//w:p", .ns_qr)) {
      # Both DrawingML and VML textboxes contain w:txbxContent. A paragraph
      # that ANCHORS a shape is not itself an inline image field.
      inside_shape <- !inherits(xml2::xml_find_first(
        paragraph, "ancestor::w:txbxContent | ancestor::wps:wsp | ancestor::v:textbox",
        .ns_qr), "xml_missing")
      text_path <- if (inside_shape) ".//w:t" else
        ".//w:t[not(ancestor::w:txbxContent) and not(ancestor::v:textbox)]"
      txt <- paste(xml2::xml_text(xml2::xml_find_all(paragraph, text_path, .ns_qr)), collapse = "")
      m <- regmatches(txt, gregexpr("\\{\\{[^{}]+\\}\\}", txt, perl = TRUE))[[1L]]
      if (!length(m)) next
      para <- if (inside_shape) "shape" else "inline"
      for (value in m) {
        field <- normalize_field_name(substr(value, 3L, nchar(value) - 2L))
        if (nzchar(field)) result[[field]] <- unique(c(result[[field]], para))
      }
    }
  }
  result
}

# Page and margin sizes are in twentieths of a point (twips). The smallest
# section is conservative for templates containing multiple Word sections.
.word_page_limits <- function(dir) {
  path <- file.path(dir, "word", "document.xml")
  xml <- xml2::read_xml(path)
  sections <- xml2::xml_find_all(xml, "//w:sectPr", .ns_qr)
  if (!length(sections)) return(list(width = 16, height = 24.7))
  sizes <- lapply(sections, function(sec) {
    sz <- xml2::xml_find_first(sec, "w:pgSz", .ns_qr)
    margins <- xml2::xml_find_first(sec, "w:pgMar", .ns_qr)
    number <- function(node, name, fallback) {
      v <- suppressWarnings(as.numeric(xml2::xml_attr(node, name, ns = .ns_qr)))
      if (length(v) != 1L || !is.finite(v) || v < 0) fallback else v
    }
    # A4 in twips, 1 inch on each side when the template omits the values.
    w <- number(sz, "w", 11906)
    h <- number(sz, "h", 16838)
    left <- number(margins, "left", 1440)
    right <- number(margins, "right", 1440)
    top <- number(margins, "top", 1440)
    bottom <- number(margins, "bottom", 1440)
    c(width = (w - left - right) / 567,
      height = (h - top - bottom) / 567)
  })
  width <- min(vapply(sizes, `[[`, numeric(1), "width"))
  height <- min(vapply(sizes, `[[`, numeric(1), "height"))
  if (!is.finite(width) || !is.finite(height) || width <= 0 || height <= 0)
    abort_quipu("errors.docx_page_dimensions_invalid")
  list(width = min(width, 35), height = min(height, 35))
}

# A table cell may be smaller than the page's writable width. Use its declared
# fixed width as an additional upper bound, without rewriting table geometry.
.word_cell_limit <- function(node, page_width) {
  cell <- xml2::xml_find_first(node, "ancestor::w:tc[1]", .ns_qr)
  if (inherits(cell, "xml_missing")) return(page_width)
  t <- xml2::xml_find_first(cell, "w:tcPr/w:tcW", .ns_qr)
  image_type <- xml2::xml_attr(t, "type", ns = .ns_qr)
  value <- suppressWarnings(as.numeric(xml2::xml_attr(t, "w", ns = .ns_qr)))
  if (length(value) != 1L || !is.finite(value) || value <= 0 ||
      !identical(image_type, "dxa")) return(page_width)
  min(page_width, max(0.2, value / 567 - 0.3))
}

# Inline images have one field-specific width; height follows source aspect
# ratio. The page/paragraph container can only reduce these dimensions.
.inline_image_dimensions <- function(state, index, node) {
  field <- names(state$images)[[index]]
  config <- if (is.list(state$options)) state$options[[field]] else NULL
  if (!is.list(config)) config <- list()  # Scalar fit options apply to shapes only.
  requested <- .validate_word_dimensions(config$width_cm %||% state$width_cm,
                                   paste0("image width for {{", field, "}}"))
  user_height <- config$max_height_cm %||% state$max_height_cm
  if (!is.null(user_height)) user_height <- .validate_word_dimensions(user_height,
                                           paste0("maximum height for {{", field, "}}"))
  dimensions <- state$dimensions[[field]]
  aspect_ratio <- as.numeric(dimensions[["height"]]) / as.numeric(dimensions[["width"]])
  max_width <- .word_cell_limit(node, state$page$width)
  max_height <- min(state$page$height, user_height %||% Inf)
  width <- min(requested, max_width, max_height / aspect_ratio, 35, 35 / aspect_ratio)
  if (!is.finite(width) || width < 0.2 || width * aspect_ratio < 0.2)
    abort_quipu("errors.docx_image_insufficient_space", field)
  c(width = round(width * 360000), height = round(width * aspect_ratio * 360000))
}

# A mapped embedded image is represented by an explicit source reference, not
# by the Excel cell's cached #VALUE! or by an ordered media filename guess.
.word_image_path <- function(value, reference, cache_dir, allow_local_images = TRUE) {
  if (!is.null(reference)) {
    file <- reference$xlsx_file
    media <- reference$media_part
    if (!is.character(file) || length(file) != 1L ||
        !file.exists(file) || !is.character(media) || length(media) != 1L)
      abort_quipu("errors.docx_excel_image_source_missing")
    parts <- .xlsx_list_parts(file)
    if (!media %in% names(parts) || !startsWith(media, "xl/media/"))
      abort_quipu("errors.docx_excel_image_relationship_invalid")
    r <- .xlsx_extract_media(file, parts, media, cache_dir,
                            max_bytes = 50 * 1024^2)
    return(r$local_path)
  }
  if (is.list(value) && is.character(value$local_path) &&
      identical(value$status, "ok")) value <- value$local_path
  if (!is.character(value) || length(value) != 1L || is.na(value) ||
      !nzchar(trimws(value))) abort_quipu("errors.docx_image_value_empty")
  value <- trimws(value)
  if (grepl("^https?://", value, ignore.case = TRUE)) {
    r <- resolve_image_url(value, cache_dir = cache_dir,
                             max_bytes = 50 * 1024^2)
    if (!identical(r$status, "ok")) {
      if (is.character(r$error_key) && length(r$error_key) == 1L &&
          !is.na(r$error_key) && nzchar(r$error_key)) {
        do.call(abort_quipu, c(list(key = r$error_key),
                              r$error_parameters %||% list()))
      }
      abort_quipu("errors.docx_remote_image_failed")
    }
    return(r$local_path)
  }
  if (!isTRUE(allow_local_images))
    abort_quipu("errors.docx_image_https_required")
  if (!file.exists(value) || dir.exists(value))
    abort_quipu("errors.docx_image_path_missing")
  value
}

.validate_word_image <- function(path) {
  if (!is.character(path) || length(path) != 1L || is.na(path) ||
      !file.exists(path) || dir.exists(path) || is.na(file.info(path)$size) ||
      file.info(path)$size < 1 || file.info(path)$size > 50 * 1024^2)
    abort_quipu("errors.docx_image_size_limit")
  image_type <- .image_signature_type(path)
  if (is.na(image_type)) abort_quipu("errors.docx_image_type_invalid")
  .detect_image_dimensions(path, image_type)
  invisible(path)
}

.prepare_word_images <- function(values, fields, cache_dir, allow_local_images = TRUE) {
  references <- attr(values, "quipu_image_refs")
  images <- list()
  for (field in fields) {
    reference <- if (is.list(references)) references[[field]] else NULL
    path <- tryCatch(.word_image_path(values[[field]], reference, cache_dir, allow_local_images),
      error = function(error) {
        if (inherits(error, "quipu_condition")) stop(error)
        abort_quipu("errors.docx_image_field_failed", field)
      })
    .validate_word_image(path)
    images[[field]] <- path
  }
  images
}

# Encode the desired physical box at a bounded screen resolution. Fit preserves
# the whole image (letterboxing); Fill crops the centre. Never stretch content.
.generate_word_image_png <- function(path, destination, width_emu, height_emu, mode) {
  if (!is.finite(width_emu) || !is.finite(height_emu) ||
      width_emu < 72000 || height_emu < 72000 ||
      width_emu > 12600000 || height_emu > 12600000)
    abort_quipu("errors.docx_image_box_invalid")
  width <- as.integer(max(16, min(2400, round(width_emu / 360000 * 120))))
  height <- as.integer(max(16, min(2400, round(height_emu / 360000 * 120))))
  original <- magick::image_read(path)
  if (length(original) > 1L) original <- original[1L]
  geometry <- sprintf("%dx%d%s", width, height,
                       if (identical(mode, "fill")) "^" else "")
  resized <- magick::image_resize(original, geometry)
  fitted <- magick::image_extent(resized, sprintf("%dx%d", width, height),
                                     gravity = "center", color = "white")
  magick::image_write(fitted, path = destination, format = "png")
  invisible(destination)
}

# The relationship is added to the CURRENT part (document, header or footer).
.new_word_image_relationship <- function(dir, part, file, counter) {
  relf <- .relationships_file(dir, part)
  dir.create(dirname(relf), recursive = TRUE, showWarnings = FALSE)
  if (file.exists(relf)) {
    xml <- xml2::read_xml(relf)
  } else {
    xml <- xml2::read_xml('<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"/>')
  }
  anteriores <- xml2::xml_attr(xml2::xml_find_all(xml,
    "//*[local-name()='Relationship']"), "Id")
  id <- paste0("rIdQpIM", counter)
  j <- 1L
  while (id %in% anteriores) {
    id <- paste0("rIdQpIM", counter, "_", j)
    j <- j + 1L
  }
  xml2::xml_add_child(xml, xml2::read_xml(sprintf(paste0(
    '<Relationship xmlns="http://schemas.openxmlformats.org/package/2006/relationships" ',
    'Id="%s" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" ',
    'Target="media/%s"/>'), id, file)))
  xml2::write_xml(xml, relf)
  id
}

.new_word_image_resource <- function(state, part, index, width, height) {
  if (is.na(index) || index < 1L || index > length(state$images))
    abort_quipu("errors.docx_image_marker_invalid")
  field <- names(state$images)[[index]]
  mode <- if (is.null(state$inline_mode))
    .normalize_word_image_options(state$options, field, state$fit) else state$inline_mode
  state$number <- state$number + 1L
  file <- sprintf("quipu_img_%04d.png", state$number)
  used <- tolower(list.files(file.path(state$dir, "word", "media")))
  while (tolower(file) %in% used) {
    state$number <- state$number + 1L
    file <- sprintf("quipu_img_%04d.png", state$number)
  }
  destination <- file.path(state$dir, "word", "media", file)
  dir.create(dirname(destination), recursive = TRUE, showWarnings = FALSE)
  .generate_word_image_png(state$images[[index]], destination, width, height, mode)
  .new_word_image_relationship(state$dir, part, file, state$number)
}

.xml_image_picture <- function(relationship, id, width, height) {
  sprintf(paste0(
    '<pic:pic %s><pic:nvPicPr>',
    '<pic:cNvPr id="%d" name="Quipu image"/><pic:cNvPicPr/>',
    '</pic:nvPicPr><pic:blipFill><a:blip r:embed="%s"/>',
    '<a:stretch><a:fillRect/></a:stretch></pic:blipFill>',
    '<pic:spPr><a:xfrm><a:off x="0" y="0"/>',
    '<a:ext cx="%d" cy="%d"/></a:xfrm>',
    '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>',
    '</pic:spPr></pic:pic>'),
    .ns_qr_xml, id, relationship, round(width), round(height))
}

.xml_image_run <- function(relationship, width, height, id) {
  sprintf(paste0(
    '<w:r %s><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0">',
    '<wp:extent cx="%d" cy="%d"/>',
    '<wp:docPr id="%d" name="Quipu image"/>',
    '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">',
    '%s</a:graphicData></a:graphic>',
    '</wp:inline></w:drawing></w:r>'),
    .ns_qr_xml, round(width), round(height), id,
    .xml_image_picture(relationship, id, width, height))
}

.shape_image_index <- function(text) {
  m <- regexec(paste0("^\\s*", .marca_imagen, "\\s*$"), text, perl = TRUE)
  match_value <- regmatches(text, m)[[1L]]
  if (length(match_value) == 2L) return(as.integer(match_value[[2L]]))
  if (grepl("@@QPIM", text, fixed = TRUE))
    abort_quipu("errors.docx_shape_image_single")
  NA_integer_
}

.insert_images_in_shapes <- function(xml, state, part) {
  used <- integer()
  shapes <- xml2::xml_find_all(xml, "//wps:wsp[.//w:t]", .ns_qr)
  for (shape in shapes) {
    txt <- paste(xml2::xml_text(xml2::xml_find_all(shape, ".//w:t", .ns_qr)), collapse = "")
    if (!grepl("@@QPIM", txt, fixed = TRUE)) next
    idx <- .shape_image_index(txt)
    position <- xml2::xml_find_first(shape,
      "ancestor::wp:anchor[1] | ancestor::wp:inline[1]", .ns_qr)
    ext <- xml2::xml_find_first(position, "wp:extent", .ns_qr)
    width <- suppressWarnings(as.numeric(xml2::xml_attr(ext, "cx")))
    height <- suppressWarnings(as.numeric(xml2::xml_attr(ext, "cy")))
    sp <- xml2::xml_find_first(shape, "wps:spPr", .ns_qr)
    geometry_node <- xml2::xml_find_first(sp, "a:prstGeom", .ns_qr)
    if (inherits(sp, "xml_missing") || inherits(geometry_node, "xml_missing") ||
        is.na(width) || is.na(height) ||
        !xml2::xml_attr(geometry_node, "prst") %in% c("rect", "roundRect", "ellipse"))
      abort_quipu("errors.docx_shape_image_unsupported")
    relationship <- .new_word_image_resource(state, part, idx, width, height)
    fills <- xml2::xml_find_all(sp,
      "a:solidFill | a:noFill | a:gradFill | a:blipFill | a:pattFill | a:grpFill",
      .ns_qr)
    if (length(fills)) xml2::xml_remove(fills)
    xml2::xml_add_sibling(geometry_node, xml2::read_xml(sprintf(
      '<a:blipFill %s><a:blip r:embed="%s"/><a:stretch><a:fillRect/></a:stretch></a:blipFill>',
      .ns_qr_xml, relationship)), .where = "after")
    if (!.preserve_word_image_border(state, idx)) {
      # Explicit a:noFill overrides a visible or inherited DrawingML outline.
      lines <- xml2::xml_find_all(sp, "a:ln", .ns_qr)
      if (length(lines)) xml2::xml_remove(lines)
      xml2::xml_add_child(sp, xml2::read_xml(sprintf(
        '<a:ln %s><a:noFill/></a:ln>', .ns_qr_xml)))
    }
    xml2::xml_remove(xml2::xml_find_all(shape, "wps:txbx", .ns_qr))
    used <- c(used, idx)
  }
  # Match legacy VML shape variants, including mc:Fallback for modern shapes.
  vml <- xml2::xml_find_all(xml,
    "//v:shape[.//w:t] | //v:rect[.//w:t] | //v:roundrect[.//w:t] | //v:oval[.//w:t]", .ns_qr)
  for (shape in vml) {
    txt <- paste(xml2::xml_text(xml2::xml_find_all(shape, ".//w:t", .ns_qr)), collapse = "")
    if (!grepl("@@QPIM", txt, fixed = TRUE)) next
    idx <- .shape_image_index(txt)
    style <- xml2::xml_attr(shape, "style")
    if (is.na(style)) style <- ""
    width <- .vml_side_emu(style, "width")
    height <- .vml_side_emu(style, "height")
    relationship <- .new_word_image_resource(state, part, idx, width, height)
    xml2::xml_remove(xml2::xml_find_all(shape, "./v:textbox | ./v:imagedata | ./v:fill", .ns_qr))
    xml2::xml_add_child(shape, xml2::read_xml(sprintf(
      '<v:imagedata %s r:id="%s" title="Quipu image"/>',
      .ns_qr_xml, relationship)))
    if (!.preserve_word_image_border(state, idx)) {
      # VML stroked=f disables the original stroke without touching geometry.
      xml2::xml_set_attr(shape, "stroked", "f")
    }
    used <- c(used, idx)
  }
  unique(used)
}

.insert_inline_images <- function(xml, state, part,
                                      counter = .drawing_count(xml)) {
  used <- integer()
  nodes <- xml2::xml_find_all(xml, ".//w:t", .ns_qr)
  for (node in nodes) {
    t <- node
    repeat {
      text <- xml2::xml_text(t)
      m <- regexec(.marca_imagen, text, perl = TRUE)[[1L]]
      if (m[[1L]] == -1L) break
      tam <- attr(m, "match.length")
      idx <- as.integer(substr(text, m[[2L]], m[[2L]] + tam[[2L]] - 1L))
      dimensions <- .inline_image_dimensions(state, idx, t)
      width <- dimensions[["width"]]
      height <- dimensions[["height"]]
      state$inline_mode <- "fit"   # The canvas matches the original aspect ratio.
      relationship <- .new_word_image_resource(state, part, idx, width, height)
      state$inline_mode <- NULL
      before <- substr(text, 1L, m[[1L]] - 1L)
      after <- substr(text, m[[1L]] + tam[[1L]], nchar(text))
      original <- xml2::xml_parent(t)
      xml2::xml_set_text(t, before)
      xml2::xml_set_attr(t, "xml:space", "preserve")
      dibujo <- xml2::xml_add_sibling(original,
        xml2::read_xml(.xml_image_run(relationship, width, height,
                                      .new_drawing_id(counter))), .where = "after")
      used <- c(used, idx)
      if (!nzchar(after)) break
      new <- xml2::read_xml(sprintf(
        '<w:r %s><w:t xml:space="preserve"/></w:r>', .ns_qr_xml))
      rpr <- xml2::xml_find_first(original, "w:rPr", .ns_qr)
      if (!inherits(rpr, "xml_missing")) xml2::xml_add_child(new, rpr, .where = 0)
      new_text <- xml2::xml_find_first(new, "w:t", .ns_qr)
      xml2::xml_set_text(new_text, after)
      r <- xml2::xml_add_sibling(dibujo, new, .where = "after")
      t <- xml2::xml_find_first(r, "w:t", .ns_qr)
    }
  }
  unique(used)
}

.new_image_markers <- function(images) {
  stats::setNames(as.list(seq_along(images)), names(images))
}
