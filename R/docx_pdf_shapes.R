# Prepare dynamic image fills for PDF converters using standard DrawingML.
# Preserve shape anchors, sizing, and all unaffected document parts.
.prepare_docx_pdf_shapes <- function(file) {
  if (!is.character(file) || length(file) != 1L || is.na(file) ||
      !file.exists(file)) {
    abort_quipu("errors.pdf_preview_docx_missing")
  }
  directory <- tempfile("quipu_pdf_figuras_")
  dir.create(directory)
  on.exit(unlink(directory, recursive = TRUE), add = TRUE)
  .unpack_docx(file, directory)
  changes <- 0L
  adjusted <- .prepare_docx_pdf_layout(directory)

  for (part in .list_docx_text_parts(directory)) {
    part_changes <- 0L
    xml <- xml2::read_xml(part)
    drawings <- xml2::xml_find_all(xml,
      "//a:graphicData[wps:wsp/wps:spPr/a:blipFill/a:blip]", .ns_qr)

    for (drawing in drawings) {
      shape <- xml2::xml_find_first(drawing, "wps:wsp", .ns_qr)
      geometry <- xml2::xml_find_first(shape,
        "wps:spPr/a:prstGeom", .ns_qr)
      # Preserve circular and custom shapes.
      if (inherits(geometry, "xml_missing") ||
          !identical(xml2::xml_attr(geometry, "prst"), "rect")) next

      blip <- xml2::xml_find_first(shape,
        "wps:spPr/a:blipFill/a:blip", .ns_qr)
      attributes <- xml2::xml_attrs(blip)
      positions <- which(grepl("(^|:)embed$", names(attributes)))
      if (length(positions) != 1L) next
      relationship <- unname(attributes[[positions]])
      # Never convert an image that is already present in the template.
      if (!grepl("^rIdQp(QR|IM)[0-9]+", relationship)) next

      frame <- xml2::xml_find_first(drawing,
        "ancestor::wp:anchor[1] | ancestor::wp:inline[1]", .ns_qr)
      dimensions <- xml2::xml_find_first(frame, "wp:extent", .ns_qr)
      width <- suppressWarnings(as.numeric(xml2::xml_attr(dimensions, "cx")))
      height <- suppressWarnings(as.numeric(xml2::xml_attr(dimensions, "cy")))
      if (!is.finite(width) || !is.finite(height) || width <= 0 || height <= 0)
        next

      drawing_properties <- xml2::xml_find_first(frame, "wp:docPr", .ns_qr)
      id <- suppressWarnings(as.integer(xml2::xml_attr(drawing_properties, "id")))
      if (is.na(id) || id < 0L) id <- 0L
      picture <- xml2::read_xml(sprintf(paste0(
        '<pic:pic %s><pic:nvPicPr><pic:cNvPr id="%d" name="Quipu PDF preview"/>',
        '<pic:cNvPicPr/></pic:nvPicPr><pic:blipFill>',
        '<a:blip r:embed="%s"/><a:stretch><a:fillRect/></a:stretch>',
        '</pic:blipFill><pic:spPr><a:xfrm><a:off x="0" y="0"/>',
        '<a:ext cx="%.0f" cy="%.0f"/></a:xfrm>',
        '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>',
        '</pic:spPr></pic:pic>'),
        .ns_qr_xml, id, relationship, width, height))

      # Preserve an explicitly defined shape outline.
      line <- xml2::xml_find_first(shape, "wps:spPr/a:ln", .ns_qr)
      if (!inherits(line, "xml_missing")) {
        properties <- xml2::xml_find_first(picture, "pic:spPr", .ns_qr)
        xml2::xml_add_child(properties, line)
      }

      xml2::xml_remove(xml2::xml_children(drawing))
      xml2::xml_set_attr(drawing, "uri",
        "http://schemas.openxmlformats.org/drawingml/2006/picture")
      xml2::xml_add_child(drawing, picture)
      changes <- changes + 1L
      part_changes <- part_changes + 1L
    }
    if (part_changes) xml2::write_xml(xml, part)
  }

  if (changes || adjusted) {
    destination <- tempfile("quipu_pdf_figuras_", fileext = ".docx")
    on.exit(unlink(destination), add = TRUE)
    files <- list.files(directory, recursive = TRUE, all.files = TRUE,
                           include.dirs = FALSE)
    files <- c("[Content_Types].xml",
                  setdiff(files, "[Content_Types].xml"))
    zip::zip(destination, files = files, root = directory, mode = "mirror")
    if (!file.exists(destination) || !isTRUE(file.info(destination)$size > 0) ||
        !isTRUE(file.copy(destination, file, overwrite = TRUE))) {
      abort_quipu("errors.pdf_preview_shape_failed")
    }
  }
  invisible(as.integer(changes))
}

# State explicitly what the PDF converter does not work out by itself.
# Only the temporary copy used for the PDF changes, never the Word file.
.prepare_docx_pdf_layout <- function(directory) {
  ns <- c(.ns_qr, w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main")
  ns <- ns[!duplicated(names(ns))]
  styles_file <- file.path(directory, "word", "styles.xml")
  styles <- if (file.exists(styles_file)) xml2::read_xml(styles_file)
  definitions <- if (is.null(styles)) list() else
    xml2::xml_find_all(styles, "//w:style[@w:type='paragraph']", ns)
  names_of <- vapply(definitions, function(style)
    xml2::xml_attr(style, "w:styleId", ns), character(1))
  # Value set by the closest style in the chain.
  inherited <- function(id, path) {
    seen <- character()
    while (length(id) == 1L && !is.na(id) && id %in% names_of && !id %in% seen) {
      seen <- c(seen, id)
      style <- definitions[[match(id, names_of)]]
      node <- xml2::xml_find_first(style, path, ns)
      if (!inherits(node, "xml_missing")) return(node)
      id <- xml2::xml_attr(xml2::xml_find_first(style, "w:basedOn", ns), "w:val", ns)
    }
    NULL
  }
  active <- function(node) !is.null(node) && !inherits(node, "xml_missing") &&
    !xml2::xml_attr(node, "w:val", ns) %in% c("0", "false")
  sizes <- list()
  changed <- 0L

  # Numbered styles may inherit the list and take only their level, as in
  # "8.1". Write the list, the level and its indentation in each style.
  numbering_file <- file.path(directory, "word", "numbering.xml")
  if (length(definitions) && file.exists(numbering_file)) {
    numbering <- xml2::read_xml(numbering_file)
    for (style in definitions) {
      own <- xml2::xml_find_first(style, "w:pPr/w:numPr", ns)
      if (inherits(own, "xml_missing")) next
      id <- xml2::xml_attr(style, "w:styleId", ns)
      number <- inherited(id, "w:pPr/w:numPr/w:numId")
      if (is.null(number)) next
      number <- xml2::xml_attr(number, "w:val", ns)
      level <- xml2::xml_attr(xml2::xml_find_first(own, "w:ilvl", ns), "w:val", ns)
      if (is.na(level)) level <- "0"
      abstract <- xml2::xml_attr(xml2::xml_find_first(numbering, sprintf(
        "//w:num[@w:numId='%s']/w:abstractNumId", number), ns), "w:val", ns)
      if (is.na(abstract)) next
      if (inherits(xml2::xml_find_first(own, "w:ilvl", ns), "xml_missing"))
        xml2::xml_add_child(own, xml2::read_xml(sprintf(
          '<w:ilvl xmlns:w="%s" w:val="%s"/>', ns[["w"]], level)), .where = 0L)
      if (inherits(xml2::xml_find_first(own, "w:numId", ns), "xml_missing"))
        xml2::xml_add_child(own, xml2::read_xml(sprintf(
          '<w:numId xmlns:w="%s" w:val="%s"/>', ns[["w"]], number)))
      indentation <- xml2::xml_find_first(numbering, sprintf(
        "//w:abstractNum[@w:abstractNumId='%s']/w:lvl[@w:ilvl='%s']/w:pPr/w:ind",
        abstract, level), ns)
      properties <- xml2::xml_parent(own)
      if (!inherits(indentation, "xml_missing") &&
          inherits(xml2::xml_find_first(properties, "w:ind", ns), "xml_missing")) {
        later <- xml2::xml_find_first(properties, paste0("w:contextualSpacing|",
          "w:mirrorIndents|w:suppressOverlap|w:jc|w:textDirection|w:textAlignment|",
          "w:textboxTightWrap|w:outlineLvl|w:divId|w:cnfStyle|w:rPr"), ns)
        if (inherits(later, "xml_missing")) xml2::xml_add_child(properties, indentation)
        else xml2::xml_add_sibling(later, indentation, .where = "before")
      }
      changed <- changed + 1L
    }
    if (changed) xml2::write_xml(styles, styles_file)
  }

  for (part in .list_docx_text_parts(directory)) {
    xml <- xml2::read_xml(part)
    before <- changed

    # Lines whose stroke comes only from the theme would be left out.
    shapes <- xml2::xml_find_all(xml,
      "//wps:wsp[wps:spPr[not(a:ln)] and wps:style/a:lnRef[@idx > 0]/a:*]", ns)
    for (shape in shapes) {
      reference <- xml2::xml_find_first(shape, "wps:style/a:lnRef", ns)
      index <- min(3L, as.integer(xml2::xml_attr(reference, "idx")))
      properties <- xml2::xml_find_first(shape, "wps:spPr", ns)
      line <- xml2::read_xml(sprintf(
        '<a:ln xmlns:a="%s" w="%d"><a:solidFill/></a:ln>', ns[["a"]],
        c(6350L, 12700L, 19050L)[[index]]))
      xml2::xml_add_child(xml2::xml_find_first(line, "a:solidFill", ns),
                          xml2::xml_find_first(reference, "a:*", ns))
      later <- xml2::xml_find_first(properties,
        "a:effectLst|a:effectDag|a:scene3d|a:sp3d|a:extLst", ns)
      if (inherits(later, "xml_missing")) xml2::xml_add_child(properties, line)
      else xml2::xml_add_sibling(later, line, .where = "before")
      changed <- changed + 1L
    }

    # A heading joined to a long paragraph would push all of it to the next page.
    follows <- xml2::xml_find_all(xml,
      "//w:p[following-sibling::*[1][self::w:p][string-length(string(.)) > 600]]", ns)
    for (paragraph in follows) {
      own <- xml2::xml_find_first(paragraph, "w:pPr/w:keepNext", ns)
      if (inherits(own, "xml_missing")) {
        id <- xml2::xml_attr(xml2::xml_find_first(paragraph, "w:pPr/w:pStyle", ns),
                             "w:val", ns)
        if (is.na(id) || !active(inherited(id, "w:pPr/w:keepNext"))) next
        xml2::xml_add_sibling(xml2::xml_find_first(paragraph, "w:pPr/w:pStyle", ns),
          xml2::read_xml(sprintf('<w:keepNext xmlns:w="%s" w:val="0"/>', ns[["w"]])))
      } else {
        if (!active(own)) next
        xml2::xml_set_attr(own, "w:val", "0", ns)
      }
      changed <- changed + 1L
    }

    # Text size inside tables: the converter may skip the paragraph style.
    for (paragraph in xml2::xml_find_all(xml, "//w:tc/w:p[w:pPr/w:pStyle]", ns)) {
      id <- xml2::xml_attr(xml2::xml_find_first(paragraph, "w:pPr/w:pStyle", ns),
                           "w:val", ns)
      if (is.null(sizes[[id]])) {
        node <- inherited(id, "w:rPr/w:sz")
        sizes[[id]] <- if (is.null(node)) "" else xml2::xml_attr(node, "w:val", ns)
      }
      if (!nzchar(sizes[[id]])) next
      runs <- xml2::xml_find_all(paragraph,
        ".//w:r[w:t and not(w:rPr/w:sz) and not(w:rPr/w:rStyle)]", ns)
      for (run in runs) {
        properties <- xml2::xml_find_first(run, "w:rPr", ns)
        if (inherits(properties, "xml_missing")) {
          xml2::xml_add_child(run, "w:rPr", .where = 0L)
          properties <- xml2::xml_find_first(run, "w:rPr", ns)
        }
        size <- xml2::read_xml(sprintf('<w:sz xmlns:w="%s" w:val="%s"/>',
                                       ns[["w"]], sizes[[id]]))
        later <- xml2::xml_find_first(properties, paste0("w:szCs|w:highlight|w:u|",
          "w:effect|w:bdr|w:shd|w:fitText|w:vertAlign|w:rtl|w:cs|w:em|w:lang"), ns)
        if (inherits(later, "xml_missing")) xml2::xml_add_child(properties, size)
        else xml2::xml_add_sibling(later, size, .where = "before")
        changed <- changed + 1L
      }
    }
    if (changed > before) xml2::write_xml(xml, part)
  }
  changed
}
