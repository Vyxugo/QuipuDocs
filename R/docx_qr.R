# QR placement in DOCX. Only this file manipulates DrawingML / VML images.
# All relationships are scoped to their XML part (document, header, footer).

.ns_qr <- c(
  w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main",
  wp = "http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing",
  a = "http://schemas.openxmlformats.org/drawingml/2006/main",
  pic = "http://schemas.openxmlformats.org/drawingml/2006/picture",
  wps = "http://schemas.microsoft.com/office/word/2010/wordprocessingShape",
  v = "urn:schemas-microsoft-com:vml",
  r = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
)

.ns_qr_xml <- paste(sprintf('xmlns:%s="%s"', names(.ns_qr), .ns_qr), collapse = " ")
.marca_qr <- "@@QPQR([0-9]+)@@"

# The media name must not overwrite an existing template image.
.prepare_qr_images <- function(dir, values, background = "white", color = "#000000",
                                  qr_fields = names(values)[is_qr_field(names(values))]) {
  media <- file.path(dir, "word", "media")
  dir.create(media, showWarnings = FALSE, recursive = TRUE)
  used <- tolower(list.files(media))
  qr <- list()
  for (field in intersect(names(values), qr_fields)) {
    v <- values[[field]]
    if (is.null(v) || length(v) != 1L || is.na(v) ||
        !nzchar(trimws(as.character(v)))) next
    idx <- length(qr) + 1L
    name <- sprintf("quipu_qr%d.png", idx)
    n <- 1L
    while (tolower(name) %in% used) {
      name <- sprintf("quipu_qr%d_%d.png", idx, n)
      n <- n + 1L
    }
    ok <- tryCatch({
      generate_qr(as.character(v), file.path(media, name), size = 400,
                 color = color, background = if (identical(background, "transparent")) "#FFFFFF00" else "#FFFFFF")
      TRUE
    }, error = function(e) {
      warn_quipu("warnings.docx_qr_field_failed", field)
      FALSE
    })
    if (ok) {
      used <- c(used, tolower(name))
      qr[[field]] <- list(idx = idx, file = name)
    }
  }
  # Keep field order and numeric indexes stable within the document.
  for (i in seq_along(qr)) qr[[i]]$idx <- i
  qr
}

# Values fed to .replace_paragraph() need a numeric marker index.
.qr_indexes <- function(qr) {
  lapply(qr, function(x) x$idx)
}

.relationships_file <- function(dir, part) {
  file.path(dirname(part), "_rels", paste0(basename(part), ".rels"))
}

.qr_relationship_ids <- function(dir, part, qr) {
  relf <- .relationships_file(dir, part)
  existing <- character()
  if (file.exists(relf)) {
    relxml <- xml2::read_xml(relf)
    nodes <- xml2::xml_find_all(relxml, "//*[local-name()='Relationship']")
    existing <- xml2::xml_attr(nodes, "Id")
  }
  plan <- character(length(qr))
  for (i in seq_along(qr)) {
    base <- sprintf("rIdQpQR%d", i)
    new <- base
    suffix <- 1L
    while (new %in% c(existing, plan)) {
      new <- sprintf("%s_%d", base, suffix)
      suffix <- suffix + 1L
    }
    plan[i] <- new
  }
  plan
}

# IDs in wp:docPr must not collide with any ID already in this part.
.drawing_count <- function(xml) {
  nodes <- xml2::xml_find_all(xml, "//wp:docPr", .ns_qr)
  ids <- suppressWarnings(as.integer(xml2::xml_attr(nodes, "id")))
  id <- new.env(parent = emptyenv())
  id$next_id <- max(c(9000L, ids[!is.na(ids)])) + 1L
  id
}

.new_drawing_id <- function(counter) {
  id <- counter$next_id
  counter$next_id <- id + 1L
  id
}

.xml_qr_picture <- function(relationship, id, width, height, offset_x = 0, offset_y = 0) {
  # Return one DrawingML picture; physical size is always square for QR.
  side <- min(width, height)
  sprintf(paste0(
    '<pic:pic %s><pic:nvPicPr>',
    '<pic:cNvPr id="%d" name="Quipu QR"/><pic:cNvPicPr/>',
    '</pic:nvPicPr><pic:blipFill><a:blip r:embed="%s"/>',
    '<a:stretch><a:fillRect/></a:stretch></pic:blipFill>',
    '<pic:spPr><a:xfrm><a:off x="%d" y="%d"/>',
    '<a:ext cx="%d" cy="%d"/></a:xfrm>',
    '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>',
    '</pic:spPr></pic:pic>'),
    .ns_qr_xml, id, relationship, offset_x, offset_y, side, side)
}

.xml_qr_run <- function(relationship, side_emu, id) {
  sprintf(paste0(
    '<w:r %s><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0">',
    '<wp:extent cx="%d" cy="%d"/>',
    '<wp:docPr id="%d" name="Quipu QR"/>',
    '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">',
    '%s</a:graphicData></a:graphic>',
    '</wp:inline></w:drawing></w:r>'),
    .ns_qr_xml, side_emu, side_emu, id,
    .xml_qr_picture(relationship, id, side_emu, side_emu))
}

.text_qr_index <- function(text) {
  m <- regexec(paste0("^\\s*", .marca_qr, "\\s*$"), text, perl = TRUE)
  matches <- regmatches(text, m)[[1]]
  if (length(matches) == 2L) return(as.integer(matches[2]))
  if (grepl("@@QPQR", text, fixed = TRUE)) {
    abort_quipu("errors.docx_shape_qr_single")
  }
  NA_integer_
}

# Insert the picture INSIDE the existing text box rather than replacing
# a:graphicData. This keeps its fill, outline, anchoring and geometry intact.
# A QR in a rectangle or ellipse is centered in the safe interior.
.qr_safe_area <- function(width, height, geometry = "rect") {
  if (!is.finite(width) || !is.finite(height) || width <= 0 || height <= 0) {
    abort_quipu("errors.docx_shape_qr_dimensions_invalid")
  }
  if (!is.character(geometry) || length(geometry) != 1L ||
      is.na(geometry)) {
    abort_quipu("errors.docx_shape_qr_geometry_invalid", "unknown")
  }
  if (geometry %in% c("rect", "roundRect")) {
    # RoundRect corners are outside the 90% safe central square.
    factor <- if (identical(geometry, "roundRect")) 0.90 else 1
    return(round(min(width, height) * factor))
  }
  if (identical(geometry, "ellipse")) {
    # Largest fully inscribed square in an ellipse, incl. its quiet zone.
    return(round(1 / sqrt(1 / width^2 + 1 / height^2)))
  }
  abort_quipu("errors.docx_shape_qr_geometry_invalid", geometry)
}

# Apply style only to a shape that actually holds a QR placeholder.
# "match" uses a white figure/outline for white QR, and no visible outline
# when the QR background is transparent. "template" leaves styling intact.
.format_qr_shape <- function(shape, background, border) {
  if (identical(border, "template")) return(invisible(NULL))
  sp <- xml2::xml_find_first(shape, "wps:spPr", .ns_qr)
  if (inherits(sp, "xml_missing")) {
    warn_quipu("warnings.docx_qr_shape_style")
    return(invisible(NULL))
  }
  solid <- function() xml2::read_xml(paste0(
    '<a:solidFill xmlns:a="', .ns_qr[["a"]], '"><a:srgbClr val="FFFFFF"/></a:solidFill>'))
  empty <- function() xml2::read_xml(paste0(
    '<a:noFill xmlns:a="', .ns_qr[["a"]], '"/>'))

  if (background %in% c("white", "transparent")) {
    fills <- xml2::xml_find_all(sp,
      "a:solidFill | a:noFill | a:gradFill | a:blipFill | a:pattFill | a:grpFill",
      .ns_qr)
    if (length(fills)) xml2::xml_remove(fills)
    shape_fill <- if (identical(background, "white")) solid() else empty()
    geometry_node <- xml2::xml_find_first(sp, "a:prstGeom | a:custGeom", .ns_qr)
    if (!inherits(geometry_node, "xml_missing")) {
      xml2::xml_add_sibling(geometry_node, shape_fill, .where = "after")
    } else {
      line <- xml2::xml_find_first(sp, "a:ln", .ns_qr)
      if (!inherits(line, "xml_missing")) {
        xml2::xml_add_sibling(line, shape_fill, .where = "before")
      } else {
        xml2::xml_add_child(sp, shape_fill)
      }
    }
  }

  line <- xml2::xml_find_first(sp, "a:ln", .ns_qr)
  new_fill <- if (identical(border, "none") ||
                      (identical(border, "match") && identical(background, "transparent"))) {
    empty()
  } else solid()
  if (inherits(line, "xml_missing")) {
    line <- xml2::xml_add_child(sp, xml2::read_xml(paste0(
      '<a:ln xmlns:a="', .ns_qr[["a"]], '"/>')))
  }
  for (n in xml2::xml_find_all(line,
    "a:solidFill | a:noFill | a:gradFill | a:blipFill | a:pattFill | a:grpFill",
    .ns_qr)) xml2::xml_remove(n)
  xml2::xml_add_child(line, new_fill, .where = 0)
  invisible(NULL)
}

.format_qr_vml <- function(shape, background, border) {
  if (identical(border, "template")) return(invisible(NULL))
  if (identical(background, "white")) {
    xml2::xml_set_attr(shape, "filled", "t")
    xml2::xml_set_attr(shape, "fillcolor", "#FFFFFF")
  } else if (identical(background, "transparent")) {
    xml2::xml_set_attr(shape, "filled", "f")
  }
  if (identical(border, "none") ||
      (identical(border, "match") && identical(background, "transparent"))) {
    xml2::xml_set_attr(shape, "stroked", "f")
  } else {
    xml2::xml_set_attr(shape, "stroked", "t")
    xml2::xml_set_attr(shape, "strokecolor", "#FFFFFF")
  }
  invisible(NULL)
}

# For a square DrawingML shape, a QR image must fill the shape itself.
# A full-size wp:inline picture inside its text box can be scaled down by Word
# paragraph/text-box layout even when the declared EMU sizes match.
# The bitmap already contains the four-module quiet zone; no text inset is
# needed. Non-square and special shapes retain the existing safe inline path.
.fill_square_qr_shape <- function(shape, relationship) {
  sp <- xml2::xml_find_first(shape, "wps:spPr", .ns_qr)
  geometry_node <- xml2::xml_find_first(sp, "a:prstGeom", .ns_qr)
  if (inherits(sp, "xml_missing") || inherits(geometry_node, "xml_missing")) {
    abort_quipu("errors.docx_shape_qr_fill_failed")
  }
  # Shape properties may have a theme or an explicit solid/gradient fill.
  # The QR picture replaces ONLY that fill; its geometry, line, position and
  # other original properties remain in place.
  fills <- xml2::xml_find_all(sp,
    "a:solidFill | a:noFill | a:gradFill | a:blipFill | a:pattFill | a:grpFill",
    .ns_qr)
  if (length(fills)) xml2::xml_remove(fills)
  fill <- xml2::read_xml(sprintf(paste0(
    '<a:blipFill %s><a:blip r:embed="%s"/>',
    '<a:stretch><a:fillRect/></a:stretch></a:blipFill>'),
    .ns_qr_xml, relationship))
  xml2::xml_add_sibling(geometry_node, fill, .where = "after")

  # A shape with the QR as its fill must not also display a text-box QR.
  # .text_qr_index() has already checked that the field is the only text.
  for (n in xml2::xml_find_all(shape,
    "wps:txbx/w:txbxContent//w:t", .ns_qr)) {
    xml2::xml_set_text(n, "")
  }
  invisible(NULL)
}

.center_qr_paragraph <- function(box) {
  ps <- xml2::xml_find_all(box, ".//w:p[.//w:t[contains(., '@@QPQR')]]", .ns_qr)
  for (p in ps) {
    pr <- xml2::xml_find_first(p, "w:pPr", .ns_qr)
    if (inherits(pr, "xml_missing")) {
      pr <- xml2::xml_add_child(p, xml2::read_xml(paste0(
        '<w:pPr xmlns:w="', .ns_qr[["w"]], '"/>')), .where = 0)
    }
    esp <- xml2::xml_find_first(pr, "w:spacing", .ns_qr)
    if (inherits(esp, "xml_missing")) esp <- xml2::xml_add_child(pr, "w:spacing")
    xml2::xml_set_attr(esp, "w:before", "0")
    xml2::xml_set_attr(esp, "w:after", "0")
    jc <- xml2::xml_find_first(pr, "w:jc", .ns_qr)
    if (inherits(jc, "xml_missing")) jc <- xml2::xml_add_child(pr, "w:jc")
    xml2::xml_set_attr(jc, "w:val", "center")
  }
}

.vml_side_emu <- function(style, property) {
  re <- paste0("(?:^|;)\\s*", property,
               "\\s*:\\s*([0-9]+(?:\\.[0-9]+)?)\\s*(pt|cm|mm|in|px)(?:\\s*;|$)")
  match_value <- regmatches(style, regexec(re, style, perl = TRUE,
                                         ignore.case = TRUE))[[1]]
  if (length(match_value) != 3L) {
    abort_quipu("errors.docx_vml_qr_unit_invalid")
  }
  factores <- c(pt = 12700, cm = 360000, mm = 36000, `in` = 914400, px = 9525)
  as.numeric(match_value[2]) * factores[[tolower(match_value[3])]]
}

.insert_qr_shapes <- function(xml, relationships, counter = .drawing_count(xml),
                              background = "white", border = "match") {
  used <- integer()
  shapes <- xml2::xml_find_all(xml, "//wps:wsp[.//w:t]", .ns_qr)
  for (shape in shapes) {
    text <- paste(xml2::xml_text(xml2::xml_find_all(shape, ".//w:t", .ns_qr)), collapse = "")
    if (!grepl("@@QPQR", text, fixed = TRUE)) next
    idx <- .text_qr_index(text)
    if (is.na(idx) || idx < 1L || idx > length(relationships)) {
      abort_quipu("errors.docx_qr_marker_invalid")
    }
    position <- xml2::xml_find_first(shape,
      "ancestor::wp:anchor[1] | ancestor::wp:inline[1]", .ns_qr)
    extent <- xml2::xml_find_first(position, "wp:extent", .ns_qr)
    width <- suppressWarnings(as.numeric(xml2::xml_attr(extent, "cx")))
    height <- suppressWarnings(as.numeric(xml2::xml_attr(extent, "cy")))
    box <- xml2::xml_find_first(shape, "wps:txbx/w:txbxContent", .ns_qr)
    if (inherits(box, "xml_missing") || is.na(width) || is.na(height) ||
        width <= 0 || height <= 0) {
      abort_quipu("errors.docx_qr_shape_textbox_invalid")
    }
    geometry_node <- xml2::xml_find_first(shape, "wps:spPr/a:prstGeom", .ns_qr)
    geometry <- if (inherits(geometry_node, "xml_missing")) "rect" else xml2::xml_attr(geometry_node, "prst")
    side <- .qr_safe_area(width, height, geometry)

    # For ordinary square shapes, draw the image ON the shape, not as a
    # paragraph inside the shape. This avoids Word's implicit inline-picture
    # shrinking and uses the full square INCLUDING the QR quiet zone.
    # "Keep template border and fill" retains the legacy inline method,
    # because an image fill would replace the user's original shape fill.
    if (identical(geometry, "rect") && abs(width - height) <= 360 &&
        !identical(border, "template")) {
      .format_qr_shape(shape, background, border)
      .fill_square_qr_shape(shape, relationships[idx])
      used <- c(used, idx)
      next
    }

    # Non-square/special shapes and "template" mode retain safe inline
    # insertion, with the side limited by their inscribed square.
    body <- xml2::xml_find_first(shape, "wps:bodyPr", .ns_qr)
    if (inherits(body, "xml_missing")) {
      body <- xml2::xml_add_child(shape, "wps:bodyPr")
    }
    for (atr in c("lIns", "rIns", "tIns", "bIns")) {
      xml2::xml_set_attr(body, atr, "0")
    }
    xml2::xml_set_attr(body, "anchor", "ctr")
    .center_qr_paragraph(box)
    .format_qr_shape(shape, background, border)
    used <- c(used, .insert_inline_qr(box, relationships, side, counter))
  }

  # Legacy VML uses its existing image fill approach for SQUARE shapes only.
  # DrawingML nested inside VML text boxes is inconsistently rendered by
  # converters, so a rectangle must fail explicitly rather than distort QR.
  # Word stores some modern shapes twice: mc:Choice (DrawingML) and
  # mc:Fallback (VML). Process both representations as ONE logical QR.
  # In particular, Word-generated square text boxes often use v:rect,
  # not v:shape, in the fallback branch. Leaving that marker behind would
  # make .insert_inline_qr() draw an unrelated 3 cm QR in the fallback.
  formas_vml <- xml2::xml_find_all(
    xml,
    "//v:shape[.//w:t] | //v:rect[.//w:t] | //v:roundrect[.//w:t] | //v:oval[.//w:t]",
    .ns_qr
  )
  for (shape in formas_vml) {
    text <- paste(xml2::xml_text(xml2::xml_find_all(shape, ".//w:t", .ns_qr)), collapse = "")
    if (!grepl("@@QPQR", text, fixed = TRUE)) next
    idx <- .text_qr_index(text)
    if (is.na(idx) || idx < 1L || idx > length(relationships)) {
      abort_quipu("errors.docx_qr_marker_invalid")
    }
    style <- xml2::xml_attr(shape, "style")
    if (is.na(style)) style <- ""
    width <- .vml_side_emu(style, "width")
    height <- .vml_side_emu(style, "height")
    if (abs(width - height) > 254) {
      abort_quipu("errors.docx_vml_qr_rectangle_unsupported")
    }
    # Preserve VML dimensions and position; apply QR appearance if requested.
    .format_qr_vml(shape, background, border)
    xml2::xml_remove(xml2::xml_find_all(shape,
      "./v:textbox | ./v:imagedata | ./v:fill", .ns_qr))
    xml2::xml_add_child(shape, xml2::read_xml(sprintf(
      '<v:imagedata %s r:id="%s" title="Quipu QR"/>',
      .ns_qr_xml, relationships[idx])))
    used <- c(used, idx)
  }
  unique(used)
}

# Inspect the SOURCE template (before replacement). This is a presentation
# hint for Shiny, not a replacement for the OOXML insertion logic.
# Markers within mc:Choice and mc:Fallback both count as a single shape use.
.template_qr_locations <- function(template, qr_fields = NULL) {
  types <- list(in_shape = FALSE, outside_shape = FALSE)
  if (!is.character(template) || length(template) != 1L ||
      is.na(template) || !file.exists(template)) return(types)
  dir <- tempfile("quipu_qr_layout_")
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  .unpack_docx(template, dir)
  has_qr <- function(nodes) {
    if (!length(nodes)) return(FALSE)
    txt <- paste(xml2::xml_text(nodes), collapse = "")
    matches <- regmatches(txt, gregexpr(.field_pattern, txt, perl = TRUE))[[1L]]
    if (!length(matches)) return(FALSE)
    names <- sub(.field_pattern, "\\1", matches, perl = TRUE)
    if (is.null(qr_fields)) any(is_qr_field(names))
    else any(normalize_field_name(names) %in% normalize_field_name(qr_fields))
  }
  for (f in .list_docx_text_parts(dir)) {
    xml <- xml2::read_xml(f)
    shapes <- xml2::xml_find_all(
      xml, "//wps:wsp | //v:shape | //v:rect | //v:roundrect | //v:oval",
      .ns_qr
    )
    if (any(vapply(shapes, function(x) has_qr(xml2::xml_find_all(
      x, ".//w:t", .ns_qr)), logical(1L)))) types$in_shape <- TRUE

    # Read only runs belonging to the paragraph itself: a paragraph that
    # CONTAINS a drawing must not inherit the nested text box's markers.
    ps <- xml2::xml_find_all(xml, paste0(
      "//w:p[not(ancestor::wps:wsp) and not(ancestor::v:shape)",
      " and not(ancestor::v:rect) and not(ancestor::v:roundrect)",
      " and not(ancestor::v:oval)]"), .ns_qr)
    if (any(vapply(ps, function(x) has_qr(xml2::xml_find_all(
      x, "./w:r/w:t | ./w:hyperlink/w:r/w:t", .ns_qr)), logical(1L)))) {
      types$outside_shape <- TRUE
    }
    if (types$in_shape && types$outside_shape) break
  }
  types
}

.insert_inline_qr <- function(xml, relationships, side_emu, counter = .drawing_count(xml)) {
  used <- integer()
  nodes <- xml2::xml_find_all(xml, ".//w:t", .ns_qr)
  for (node in nodes) {
    t <- node
    repeat {
      s <- xml2::xml_text(t)
      m <- regexec(.marca_qr, s)[[1]]
      if (m[1] == -1L) break
      tam <- attr(m, "match.length")
      idx <- as.integer(substr(s, m[2], m[2] + tam[2] - 1L))
      if (is.na(idx) || idx < 1L || idx > length(relationships)) abort_quipu("errors.docx_qr_marker_invalid")
      before <- substr(s, 1, m[1] - 1L)
      after <- substr(s, m[1] + tam[1], nchar(s))
      original <- xml2::xml_parent(t)
      xml2::xml_set_text(t, before)
      xml2::xml_set_attr(t, "xml:space", "preserve")
      dibujo <- xml2::xml_add_sibling(original,
        xml2::read_xml(.xml_qr_run(relationships[idx], side_emu,
                                  .new_drawing_id(counter))), .where = "after")
      used <- c(used, idx)
      if (!nzchar(after)) break
      new <- xml2::read_xml(sprintf('<w:r %s><w:t xml:space="preserve"/></w:r>', .ns_qr_xml))
      rpr <- xml2::xml_find_first(original, "w:rPr", .ns_qr)
      if (!inherits(rpr, "xml_missing")) xml2::xml_add_child(new, rpr, .where = 0)
      text <- xml2::xml_find_first(new, "w:t", .ns_qr)
      xml2::xml_set_text(text, after)
      r <- xml2::xml_add_sibling(dibujo, new, .where = "after")
      t <- xml2::xml_find_first(r, "w:t", .ns_qr)
    }
  }
  unique(used)
}

.register_qr_part <- function(dir, part, qr, relationships, indexes) {
  relf <- .relationships_file(dir, part)
  dir.create(dirname(relf), recursive = TRUE, showWarnings = FALSE)
  if (file.exists(relf)) {
    rel <- xml2::read_xml(relf)
  } else {
    rel <- xml2::read_xml(paste0(
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"/>'))
  }
  for (i in unique(indexes)) {
    xml2::xml_add_child(rel, xml2::read_xml(sprintf(paste0(
      '<Relationship xmlns="http://schemas.openxmlformats.org/package/2006/relationships" ',
      'Id="%s" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" ',
      'Target="media/%s"/>'), relationships[i], qr[[i]]$file)))
  }
  xml2::write_xml(rel, relf)
}

.register_png_content_type <- function(dir) {
  f <- file.path(dir, "[Content_Types].xml")
  xml <- xml2::read_xml(f)
  existing <- xml2::xml_find_all(xml, "//*[local-name()='Default']")
  ext <- tolower(xml2::xml_attr(existing, "Extension"))
  if (!"png" %in% ext) {
    xml2::xml_add_child(xml, xml2::read_xml(paste0(
      '<Default xmlns="http://schemas.openxmlformats.org/package/2006/content-types" ',
      'Extension="png" ContentType="image/png"/>')))
    xml2::write_xml(xml, f)
  }
}
