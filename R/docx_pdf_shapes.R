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

  if (changes) {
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
