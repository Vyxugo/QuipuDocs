# Apply a journal template to a manuscript.
# The author's own DOCX package is kept as the base, so equations, notes,
# charts and links are never converted; only styles, page setup, headers and
# footers come from the journal.

.ms_escape <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub("\"", "&quot;", x, fixed = TRUE)
}

.ms_read_text <- function(path) {
  text <- readChar(path, file.info(path)$size, useBytes = TRUE)
  Encoding(text) <- "UTF-8"
  text
}

.ms_write_text <- function(text, path) {
  connection <- file(path, open = "wb")
  on.exit(close(connection))
  writeBin(charToRaw(enc2utf8(text)), connection)
}

.ms_insert_before <- function(text, marker, addition) {
  position <- regexpr(marker, text, fixed = TRUE)
  if (position < 0L) abort_quipu("errors.manuscript_format_failed")
  paste0(substr(text, 1L, position - 1L), addition,
         substr(text, position, nchar(text)))
}

.ms_part_children <- function(path, xpath) {
  nodes <- xml2::xml_find_all(xml2::read_xml(path), xpath, .ns_ms)
  vapply(seq_along(nodes), function(i) .ms_xml(nodes[[i]]), character(1))
}

# Replace the manuscript styles with those of the journal. Table styles used
# by the author are carried over under a private name.
.ms_install_styles <- function(directory, template_directory, information,
                               choices, document) {
  template_path <- file.path(template_directory, "word", "styles.xml")
  text <- .ms_read_text(template_path)
  manuscript_path <- file.path(directory, "word", "styles.xml")
  extra <- character()
  used <- unique(xml2::xml_attr(xml2::xml_find_all(
    document, "//w:tblStyle", .ns_ms), "val"))
  tables <- character()
  if (length(used) && file.exists(manuscript_path)) {
    source <- xml2::read_xml(manuscript_path)
    nodes <- xml2::xml_find_all(source, "/w:styles/w:style[@w:type='table']", .ns_ms)
    ids <- xml2::xml_attr(nodes, "styleId")
    based <- xml2::xml_attr(xml2::xml_find_first(nodes, "w:basedOn", .ns_ms), "val")
    wanted <- intersect(used, ids)
    repeat {
      parents <- setdiff(stats::na.omit(based[ids %in% wanted]), wanted)
      parents <- intersect(parents, ids)
      if (!length(parents)) break
      wanted <- c(wanted, parents)
    }
    for (i in which(ids %in% wanted)) {
      node <- nodes[[i]]
      new_id <- paste0("QuipuTable", match(ids[[i]], ids))
      tables[[ids[[i]]]] <- new_id
      xml2::xml_set_attr(node, "w:styleId", new_id, .ns_ms)
      xml2::xml_set_attr(node, "w:default", NULL, .ns_ms)
      xml2::xml_set_attr(xml2::xml_find_first(node, "w:name", .ns_ms),
                         "w:val", paste("Quipu", new_id), .ns_ms)
      parent <- xml2::xml_find_first(node, "w:basedOn", .ns_ms)
      if (!is.na(xml2::xml_name(parent))) {
        if (based[[i]] %in% ids) {
          xml2::xml_set_attr(parent, "w:val",
            paste0("QuipuTable", match(based[[i]], ids)), .ns_ms)
        } else xml2::xml_remove(parent)
      }
      extra <- c(extra, gsub(" xmlns:[A-Za-z0-9]+=\"[^\"]*\"", "", .ms_xml(node)))
    }
    # Extension prefixes may not be declared by the journal's style sheet.
    declared <- regmatches(text, gregexpr("xmlns:[A-Za-z0-9]+=", text))[[1L]]
    declared <- sub("=$", "", sub("^xmlns:", "", declared))
    for (prefix in setdiff(c("w14", "w15", "w16", "mc", "wp", "r"), declared))
      extra <- gsub(paste0(" ", prefix, ":[A-Za-z]+=\"[^\"]*\""), "", extra)
  }

  assigned <- character()
  for (role in names(choices)) {
    choice <- choices[[role]]
    if (!nzchar(choice[["paragraph"]]) && !nzchar(choice[["run"]])) {
      assigned[[role]] <- choice[["style"]]
      next
    }
    id <- paste0("Quipu", gsub("(^|_)([a-z])", "\\U\\2", role, perl = TRUE))
    label <- paste("Quipu", gsub("_", " ", role))
    extra <- c(extra, paste0(
      '<w:style w:type="paragraph" w:customStyle="1" w:styleId="', id,
      '"><w:name w:val="', label, '"/><w:basedOn w:val="',
      .ms_escape(choice[["style"]]), '"/><w:qFormat/>',
      if (nzchar(choice[["paragraph"]]))
        paste0("<w:pPr>", choice[["paragraph"]], "</w:pPr>"),
      if (nzchar(choice[["run"]])) paste0("<w:rPr>", choice[["run"]], "</w:rPr>"),
      "</w:style>"))
    assigned[[role]] <- id
  }
  text <- .ms_insert_before(text, "</w:styles>", paste(extra, collapse = ""))
  # Journal numbering is appended with an offset to avoid clashes.
  text <- gsub("(<w:numId w:val=\")([1-9][0-9]*)\"", "\\190\\2\"", text)
  .ms_write_text(text, manuscript_path)
  list(roles = assigned, tables = tables)
}

.ms_install_numbering <- function(directory, template_directory, add_part) {
  source <- file.path(template_directory, "word", "numbering.xml")
  if (!file.exists(source)) return(invisible())
  target <- file.path(directory, "word", "numbering.xml")
  xml <- .ms_read_text(source)
  xml <- gsub("<w:lvlPicBulletId [^>]*/>", "", xml)
  xml <- gsub("(<w:abstractNum(Id)? [^>]*?w:(abstractNumId|val)=\")([0-9]+)\"",
              "\\190\\4\"", xml, perl = TRUE)
  xml <- gsub("(<w:num [^>]*?w:numId=\")([0-9]+)\"", "\\190\\2\"", xml, perl = TRUE)
  if (!file.exists(target)) {
    .ms_write_text(gsub("<w:numPicBullet .*?</w:numPicBullet>", "", xml), target)
    add_part("numbering.xml", "numbering",
      "application/vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml")
    return(invisible())
  }
  temporary <- tempfile(fileext = ".xml")
  on.exit(unlink(temporary))
  .ms_write_text(xml, temporary)
  clean <- function(x) {
    x <- gsub(" xmlns:[A-Za-z0-9]+=\"[^\"]*\"", "", x)
    x <- gsub(" w1[0-9a-z]*:[A-Za-z]+=\"[^\"]*\"", "", x)
    x[!grepl("AlternateContent", x, fixed = TRUE)]
  }
  definitions <- clean(.ms_part_children(temporary, "/w:numbering/w:abstractNum"))
  instances <- clean(.ms_part_children(temporary, "/w:numbering/w:num"))
  text <- .ms_read_text(target)
  if (!grepl("</w:numbering>", text, fixed = TRUE)) {
    .ms_write_text(xml, target)
    return(invisible())
  }
  # Abstract definitions must precede every numbering instance.
  marker <- if (grepl("<w:num ", text, fixed = TRUE)) "<w:num " else "</w:numbering>"
  text <- .ms_insert_before(text, marker, paste(definitions, collapse = ""))
  text <- .ms_insert_before(text, "</w:numbering>", paste(instances, collapse = ""))
  .ms_write_text(text, target)
}

# Copy the journal headers and footers with their own pictures.
.ms_install_headers <- function(directory, template_directory, section,
                                add_part, add_extension) {
  references <- xml2::xml_find_all(
    section, "w:headerReference | w:footerReference", .ns_ms)
  relations_path <- file.path(template_directory, "word", "_rels",
                              "document.xml.rels")
  if (!length(references) || !file.exists(relations_path)) return("")
  relations <- xml2::xml_children(xml2::read_xml(relations_path))
  relation_ids <- xml2::xml_attr(relations, "Id")
  output <- character()
  for (i in seq_along(references)) {
    node <- references[[i]]
    index <- match(xml2::xml_attr(node, "r:id", .ns_ms), relation_ids)
    if (is.na(index)) next
    source_name <- basename(xml2::xml_attr(relations[[index]], "Target"))
    source <- file.path(template_directory, "word", source_name)
    if (!file.exists(source)) next
    tag <- xml2::xml_name(node)
    kind <- sub("Reference$", "", tag)
    name <- paste0("quipu_journal_", i, "_", kind, ".xml")
    # Word rejects the file when a header drawing repeats a drawing id that
    # the manuscript already uses, so journal drawings get their own range.
    part <- xml2::read_xml(source)
    drawings <- xml2::xml_find_all(part, "//wp:docPr", .ns_ms)
    if (length(drawings)) xml2::xml_set_attr(drawings, "id",
      sprintf("%.0f", 9e5 + 1000 * i + seq_along(drawings)))
    xml2::write_xml(part, file.path(directory, "word", name))
    part_relations <- file.path(template_directory, "word", "_rels",
                                paste0(source_name, ".rels"))
    if (file.exists(part_relations)) {
      xml <- xml2::read_xml(part_relations)
      for (relation in xml2::xml_children(xml)) {
        if (identical(xml2::xml_attr(relation, "TargetMode"), "External")) next
        old <- xml2::xml_attr(relation, "Target")
        media <- file.path(template_directory, "word", "media", basename(old))
        if (!grepl("media/", old, fixed = TRUE) || !file.exists(media)) next
        new_name <- paste0("quipu_journal_", basename(old))
        dir.create(file.path(directory, "word", "media"), showWarnings = FALSE)
        file.copy(media, file.path(directory, "word", "media", new_name),
                  overwrite = TRUE)
        add_extension(tolower(tools::file_ext(old)))
        xml2::xml_set_attr(relation, "Target", paste0("media/", new_name))
      }
      dir.create(file.path(directory, "word", "_rels"), showWarnings = FALSE)
      xml2::write_xml(xml, file.path(directory, "word", "_rels",
                                     paste0(name, ".rels")))
    }
    id <- add_part(name, kind, paste0(
      "application/vnd.openxmlformats-officedocument.wordprocessingml.",
      kind, "+xml"))
    output <- c(output, sprintf('<w:%s w:type="%s" r:id="%s"/>', tag,
      xml2::xml_attr(node, "type"), id))
  }
  paste(output, collapse = "")
}

# Page geometry in twips, taken from the journal.
.ms_page <- function(section) {
  value <- function(tag, attribute, default) {
    x <- suppressWarnings(as.numeric(xml2::xml_attr(
      xml2::xml_find_first(section, paste0("w:", tag), .ns_ms), attribute)))
    if (is.finite(x)) x else default
  }
  list(width = value("pgSz", "w", 11906), height = value("pgSz", "h", 16838),
       left = value("pgMar", "left", 1440), right = value("pgMar", "right", 1440),
       top = value("pgMar", "top", 1440), bottom = value("pgMar", "bottom", 1440))
}

.ms_section_xml <- function(section, headers, landscape, first) {
  copy <- xml2::read_xml(.ms_xml(xml2::xml_root(section)))
  copies <- xml2::xml_find_all(copy, "//w:body//w:sectPr", .ns_ms)
  copy <- copies[[length(copies)]]
  xml2::xml_remove(xml2::xml_find_all(copy, paste0("w:headerReference | ",
    "w:footerReference | w:sectPrChange | w:type | w:printerSettings | ",
    "w:footnotePr | w:endnotePr"), .ns_ms))
  if (!first) xml2::xml_remove(xml2::xml_find_all(
    copy, "w:titlePg | w:pgNumType", .ns_ms))
  columns <- xml2::xml_find_first(copy, "w:cols", .ns_ms)
  if (!is.na(xml2::xml_name(columns))) {
    xml2::xml_remove(xml2::xml_children(columns))
    for (name in c("w:num", "w:equalWidth", "w:sep"))
      xml2::xml_set_attr(columns, name, NULL, .ns_ms)
  }
  size <- xml2::xml_find_first(copy, "w:pgSz", .ns_ms)
  if (landscape && !is.na(xml2::xml_name(size))) {
    width <- xml2::xml_attr(size, "w")
    height <- xml2::xml_attr(size, "h")
    xml2::xml_set_attr(size, "w:w", height, .ns_ms)
    xml2::xml_set_attr(size, "w:h", width, .ns_ms)
    xml2::xml_set_attr(size, "w:orient", "landscape", .ns_ms)
    xml2::xml_set_attr(size, "w:code", NULL, .ns_ms)
  }
  inner <- .ms_property_xml(copy)
  paste0("<w:sectPr>", if (first) headers, '<w:type w:val="nextPage"/>',
         inner, "</w:sectPr>")
}

.ms_run_keep <- c("b", "bCs", "i", "iCs", "caps", "smallCaps", "strike",
  "dstrike", "vertAlign", "u", "lang", "ins", "del", "rPrChange", "noProof",
  "oMath")
.ms_run_order <- c("b", "bCs", "i", "iCs", "caps", "smallCaps", "strike",
  "dstrike", "noProof", "oMath", "sz", "szCs", "u", "shd", "vertAlign", "lang")

# Drop the author's fonts, sizes and colors but keep meaningful emphasis.
.ms_clean_runs <- function(paragraph, flat_bold, flat_italic, keep_size = FALSE) {
  allowed <- c(.ms_run_keep, if (keep_size) c("sz", "szCs", "shd"))
  test <- paste(paste0("not(self::w:", allowed, ")"), collapse = " and ")
  drop <- xml2::xml_find_all(paragraph, paste0(
    ".//w:rPr[not(ancestor::m:oMath)]/*[", test, "]"), .ns_ms)
  if (length(drop)) xml2::xml_remove(drop)
  off <- paste0(".//w:rPr[not(ancestor::m:oMath)]/*[",
    "(self::w:b or self::w:bCs or self::w:i or self::w:iCs or self::w:caps or ",
    "self::w:smallCaps or self::w:strike or self::w:dstrike) and ",
    "(@w:val='0' or @w:val='false')]",
    " | .//w:rPr/w:u[@w:val='none'] | .//w:hyperlink//w:rPr/w:u",
    " | .//w:rPr/w:vertAlign[@w:val='baseline']")
  drop <- xml2::xml_find_all(paragraph, off, .ns_ms)
  if (length(drop)) xml2::xml_remove(drop)
  flat <- c(if (flat_bold) c("w:b", "w:bCs"), if (flat_italic) c("w:i", "w:iCs"))
  if (length(flat)) {
    drop <- xml2::xml_find_all(paragraph, paste(paste0(
      ".//w:rPr[not(ancestor::m:oMath)]/", flat), collapse = " | "), .ns_ms)
    if (length(drop)) xml2::xml_remove(drop)
  }
  invisible(paragraph)
}

# Scale pictures that exceed the text area of the journal.
.ms_fit_pictures <- function(node, width, height) {
  for (frame in xml2::xml_find_all(node, ".//wp:inline | .//wp:anchor", .ns_ms)) {
    extent <- xml2::xml_find_first(frame, "wp:extent", .ns_ms)
    cx <- suppressWarnings(as.numeric(xml2::xml_attr(extent, "cx")))
    cy <- suppressWarnings(as.numeric(xml2::xml_attr(extent, "cy")))
    if (!is.finite(cx) || !is.finite(cy) || cx <= 0 || cy <= 0) next
    ratio <- min(1, width / cx, height / cy)
    if (ratio >= 1) next
    sizes <- c(list(extent), as.list(xml2::xml_find_all(
      frame, ".//a:xfrm/a:ext", .ns_ms)))
    for (size in sizes) {
      for (name in c("cx", "cy")) {
        value <- suppressWarnings(as.numeric(xml2::xml_attr(size, name)))
        if (is.finite(value))
          xml2::xml_set_attr(size, name, sprintf("%.0f", value * ratio))
      }
    }
  }
}

# Bold only the leading label of a caption, as in "Table 1." or "Keywords:".
.ms_label_pattern <- paste0("^\\s*((supplementary |extended data )?",
  "(table|figure|fig|tabla|cuadro|figura|scheme|chart)\\.?\\s*[a-z]?[0-9]+[a-z]?\\s*[.:|]?|",
  "(key ?words|index terms|palabras[ -]clave)\\s*[:.])")
.ms_embolden_label <- function(paragraph) {
  text <- xml2::xml_text(xml2::xml_find_all(paragraph, ".//w:r/w:t", .ns_ms))
  label <- regmatches(paste(text, collapse = ""), regexpr(.ms_label_pattern,
    paste(text, collapse = ""), ignore.case = TRUE, perl = TRUE))
  if (!length(label)) return(invisible())
  left <- nchar(label)
  for (run in xml2::xml_find_all(paragraph, ".//w:r[w:t]", .ns_ms)) {
    if (left <= 0L) break
    parts <- xml2::xml_find_all(run, "w:t", .ns_ms)
    if (length(parts) != 1L) break
    value <- xml2::xml_text(parts[[1L]])
    if (nchar(value) > left) {
      # Split the run: the copy that follows keeps the rest of the text.
      xml2::xml_add_sibling(run, run, .where = "after")
      rest <- xml2::xml_find_first(run, "following-sibling::w:r[1]", .ns_ms)
      others <- xml2::xml_find_all(rest, "*[not(self::w:rPr or self::w:t)]", .ns_ms)
      if (length(others)) xml2::xml_remove(others)
      tail <- xml2::xml_find_first(rest, "w:t", .ns_ms)
      xml2::xml_set_text(tail, substring(value, left + 1L))
      xml2::xml_set_attr(tail, "xml:space", "preserve")
      xml2::xml_set_text(parts[[1L]], substr(value, 1L, left))
      xml2::xml_set_attr(parts[[1L]], "xml:space", "preserve")
    }
    left <- left - nchar(value)
    properties <- xml2::xml_find_first(run, "w:rPr", .ns_ms)
    if (is.na(xml2::xml_name(properties))) {
      xml2::xml_add_child(run, "w:rPr", .where = 0L)
      properties <- xml2::xml_find_first(run, "w:rPr", .ns_ms)
    }
    if (is.na(xml2::xml_name(xml2::xml_find_first(properties, "w:b", .ns_ms))))
      xml2::xml_add_child(properties, "w:b", .where = 0L)
  }
  invisible()
}

# Horizontal rules above and below the header and at the end of the table.
.ms_rule_table <- function(table) {
  drop <- xml2::xml_find_all(table, paste0("w:tblPr/w:tblBorders | w:tblPr/w:tblStyle | ",
    "w:tblPr/w:tblLook | w:tr/w:tc/w:tcPr/w:tcBorders | w:tr/w:tc/w:tcPr/w:shd | ",
    "w:tr/w:tblPrEx"), .ns_ms)
  if (length(drop)) xml2::xml_remove(drop)
  insert <- function(parent, name, before) {
    later <- xml2::xml_find_first(parent, paste0("w:", before, collapse = " | "), .ns_ms)
    if (is.na(xml2::xml_name(later))) xml2::xml_add_child(parent, name)
      else xml2::xml_add_sibling(later, name, .where = "before")
    xml2::xml_find_first(parent, name, .ns_ms)
  }
  rule <- function(node, edge, size) xml2::xml_add_child(node, paste0("w:", edge),
    "w:val" = "single", "w:sz" = size, "w:space" = "0", "w:color" = "auto")
  properties <- xml2::xml_find_first(table, "w:tblPr", .ns_ms)
  borders <- insert(properties, "w:tblBorders",
    c("shd", "tblLayout", "tblCellMar", "tblLook", "tblCaption", "tblDescription"))
  rule(borders, "top", "8")
  rule(borders, "bottom", "8")
  rows <- xml2::xml_find_all(table, "w:tr", .ns_ms)
  if (length(rows) < 2L) return(invisible())
  # Marked header rows, plus rows covered by a merged header cell.
  marked <- !is.na(xml2::xml_name(xml2::xml_find_first(
    rows, "w:trPr/w:tblHeader[not(@w:val='0' or @w:val='false')]", .ns_ms)))
  last <- 1L
  while (last < length(rows) - 1L && marked[[last]] && marked[[last + 1L]]) last <- last + 1L
  continues <- function(row) length(xml2::xml_find_all(rows[[row]],
    "w:tc/w:tcPr/w:vMerge[not(@w:val='restart')]", .ns_ms)) > 0L
  while (last < length(rows) - 1L && last < 4L && continues(last + 1L) &&
         length(xml2::xml_find_all(rows[[1L]],
           "w:tc/w:tcPr/w:vMerge[@w:val='restart']", .ns_ms))) last <- last + 1L
  for (cell in xml2::xml_find_all(rows[[last]], "w:tc", .ns_ms)) {
    settings <- xml2::xml_find_first(cell, "w:tcPr", .ns_ms)
    if (is.na(xml2::xml_name(settings))) {
      xml2::xml_add_child(cell, "w:tcPr", .where = 0L)
      settings <- xml2::xml_find_first(cell, "w:tcPr", .ns_ms)
    }
    rule(insert(settings, "w:tcBorders", c("shd", "noWrap", "tcMar", "textDirection",
      "tcFitText", "vAlign", "hideMark")), "bottom", "4")
  }
  invisible()
}

# Long tables repeat their header row on every page and do not split a row.
.ms_repeat_header <- function(table) {
  rows <- xml2::xml_find_all(table, "w:tr", .ns_ms)
  if (length(rows) < 3L) return(invisible())
  # 'Google Docs' writes both settings in every row, switched off.
  off <- xml2::xml_find_all(table, paste0("w:tr/w:trPr/w:", c("tblHeader", "cantSplit"),
    "[@w:val='0' or @w:val='false']", collapse = " | "), .ns_ms)
  if (length(off)) xml2::xml_remove(off)
  marked <- xml2::xml_find_all(table, "w:tr/w:trPr/w:tblHeader", .ns_ms)
  # Merged cells that continue below would repeat only half of the header.
  merged <- xml2::xml_find_all(rows[[1L]], "w:tc/w:tcPr/w:vMerge", .ns_ms)
  for (index in seq_along(rows)) {
    first <- index == 1L && !length(marked) && !length(merged)
    settings <- xml2::xml_find_first(rows[[index]], "w:trPr", .ns_ms)
    if (is.na(xml2::xml_name(settings))) {
      before <- xml2::xml_find_first(rows[[index]], "w:tblPrEx", .ns_ms)
      if (is.na(xml2::xml_name(before)))
        xml2::xml_add_child(rows[[index]], "w:trPr", .where = 0L)
      else xml2::xml_add_sibling(before, "w:trPr", .where = "after")
      settings <- xml2::xml_find_first(rows[[index]], "w:trPr", .ns_ms)
    }
    if (is.na(xml2::xml_name(xml2::xml_find_first(settings, "w:cantSplit", .ns_ms))))
      xml2::xml_add_child(settings, "w:cantSplit", .where = 0L)
    if (first) xml2::xml_add_child(settings, "w:tblHeader", .where = 1L)
  }
  invisible()
}

.ms_fit_table <- function(table, tables, body_style, available, indent,
                          ruled = FALSE) {
  if (ruled) .ms_rule_table(table)
  .ms_repeat_header(table)
  # Row heights and cell margins of the original leave uneven rows.
  uneven <- xml2::xml_find_all(table, paste0(
    "w:tr/w:trPr/w:trHeight | w:tr/w:tc/w:tcPr/w:tcMar"), .ns_ms)
  if (length(uneven)) xml2::xml_remove(uneven)
  properties <- xml2::xml_find_first(table, "w:tblPr", .ns_ms)
  style <- xml2::xml_find_first(properties, "w:tblStyle", .ns_ms)
  if (!is.na(xml2::xml_name(style))) {
    id <- xml2::xml_attr(style, "val")
    if (id %in% names(tables))
      xml2::xml_set_attr(style, "w:val", tables[[id]], .ns_ms)
    else xml2::xml_remove(style)
  }
  columns <- xml2::xml_find_all(table, "w:tblGrid/w:gridCol", .ns_ms)
  widths <- suppressWarnings(as.numeric(xml2::xml_attr(columns, "w")))
  total <- sum(widths)
  if (is.finite(total) && total > available) {
    ratio <- available / total
    xml2::xml_set_attr(columns, "w:w", sprintf("%.0f", widths * ratio), .ns_ms)
    cells <- xml2::xml_find_all(table,
      "w:tr/w:tc/w:tcPr/w:tcW[@w:type='dxa'] | w:tblPr/w:tblW[@w:type='dxa']", .ns_ms)
    value <- suppressWarnings(as.numeric(xml2::xml_attr(cells, "w")))
    ok <- is.finite(value)
    if (any(ok)) xml2::xml_set_attr(cells[ok], "w:w",
      sprintf("%.0f", pmin(available, value[ok] * ratio)), .ns_ms)
    total <- available
  }
  # Place the table inside the text column when it fits there.
  offset <- if (is.finite(total) && total <= available - indent) indent else 0
  current <- xml2::xml_find_first(properties, "w:tblInd", .ns_ms)
  if (!is.na(xml2::xml_name(current))) {
    xml2::xml_set_attr(current, "w:w", sprintf("%.0f", offset), .ns_ms)
    xml2::xml_set_attr(current, "w:type", "dxa", .ns_ms)
  }
  for (paragraph in xml2::xml_find_all(table, ".//w:p", .ns_ms)) {
    .ms_clean_runs(paragraph, FALSE, FALSE, keep_size = !nzchar(body_style))
    settings <- xml2::xml_find_first(paragraph, "w:pPr", .ns_ms)
    if (is.na(xml2::xml_name(settings))) {
      if (!nzchar(body_style)) next
      xml2::xml_add_child(paragraph, "w:pPr", .where = 0L)
      settings <- xml2::xml_find_first(paragraph, "w:pPr", .ns_ms)
    }
    old <- xml2::xml_find_all(settings, "w:pStyle", .ns_ms)
    if (length(old)) xml2::xml_remove(old)
    if (nzchar(body_style)) {
      drop <- xml2::xml_find_all(settings, "w:spacing | w:ind", .ns_ms)
      if (length(drop)) xml2::xml_remove(drop)
      xml2::xml_add_child(settings, "w:pStyle", "w:val" = body_style, .where = 0L)
    }
  }
}

# Text, tables, pictures and equations used to prove nothing was lost.
.ms_inventory <- function(nodes) {
  count <- function(xpath) sum(vapply(seq_along(nodes), function(i)
    length(xml2::xml_find_all(nodes[[i]], xpath, .ns_ms)), integer(1)))
  text <- vapply(seq_along(nodes), function(i)
    gsub("[[:space:]]+", "", .ms_node_text(nodes[[i]])), character(1))
  list(text = sort(text[nzchar(text)], method = "radix"),
       tables = count("descendant-or-self::w:tbl"),
       pictures = count(".//w:drawing | .//w:pict | .//w:object"),
       equations = count(".//m:oMath"),
       links = count(".//w:hyperlink"),
       notes = count(".//w:footnoteReference | .//w:endnoteReference"))
}

# Group each table or figure with its own caption and notes. Tables go first.
.ms_object_groups <- function(order, roles, parts) {
  captions <- c("table_caption", "figure_caption")
  objects <- c("table", "figure")
  groups <- list()
  current <- NULL
  close <- function() {
    if (!is.null(current) && current$object)
      groups[[length(groups) + 1L]] <<- current
    current <<- NULL
  }
  for (position in seq_along(order)) {
    block <- order[[position]]
    role <- roles[[block]]
    if (role == "keep") next
    if (!role %in% c(captions, objects, "table_note")) { close(); next }
    if (role %in% captions) {
      text <- parts$text[[match(block, parts$block)]]
      number <- regmatches(text, regexpr("[0-9]+", text))
      label <- paste(role, if (length(number)) number else "")
      if (!is.null(current) && !is.null(current$label) &&
          (!identical(current$label, label) || (!length(number) &&
            !current$last %in% captions))) close()
    } else if (role %in% objects && !is.null(current) && current$object &&
               current$last %in% c(captions, "table_note")) close()
    if (is.null(current)) {
      if (role == "table_note") next
      current <- list(blocks = integer(), object = FALSE, label = NULL, kind = role)
    }
    if (role %in% captions) {
      current$label <- label
      current$kind <- role
    }
    current$object <- current$object || role %in% objects
    current$blocks <- c(current$blocks, block)
    current$last <- role
  }
  close()
  is_table <- vapply(groups, function(group)
    group$kind %in% c("table", "table_caption"), logical(1))
  lapply(c(groups[is_table], groups[!is_table]), `[[`, "blocks")
}

.ms_required <- c("title", "authors", "affiliation", "abstract", "keywords",
                  "reference")

# Number captions such as "Figure: ..." and every mention linked to them.
# Google Docs keeps those links ("#fig_map") but its export has no numbers.
# With apply = FALSE it only reports what is missing.
.ms_number_captions <- function(document, nodes, roles, order, apply) {
  pattern <- c(
    figure = "^\\s*(figure|figura|fig|scheme|esquema)\\.?(?=\\s*([:.|\u2013-]|$))",
    table = "^\\s*(table|tabla|cuadro|tabela|quadro)\\.?(?=\\s*([:.|\u2013-]|$))")
  whole <- "^\\s*(figure|figura|fig|scheme|esquema|table|tabla|cuadro|tabela|quadro)\\.?\\s*$"
  result <- list(missing = 0L, mixed = FALSE, unlinked = 0L, sequence = character())
  text_nodes <- function(node) xml2::xml_find_all(node, ".//w:r/w:t", .ns_ms)
  text_of <- function(node) paste(xml2::xml_text(text_nodes(node)), collapse = "")
  # Write the number right after the label, wherever its run ends.
  insert <- function(node, position, number) {
    for (item in text_nodes(node)) {
      value <- xml2::xml_text(item)
      if (position <= nchar(value)) {
        xml2::xml_set_text(item, paste0(substr(value, 1L, position), " ", number,
                                        substring(value, position + 1L)))
        xml2::xml_set_attr(item, "xml:space", "preserve")
        return(invisible())
      }
      position <- position - nchar(value)
    }
  }
  known <- character()
  captions <- integer()
  for (kind in names(pattern)) {
    blocks <- order[roles[order] == paste0(kind, "_caption")]
    if (!length(blocks)) next
    texts <- vapply(blocks, function(i) text_of(nodes[[i]]), character(1))
    found <- regexpr(pattern[[kind]], texts, ignore.case = TRUE, perl = TRUE)
    bare <- found > 0L
    result$missing <- result$missing + sum(bare)
    # Never guess when the author already numbered some of them.
    if (any(bare) && !all(bare)) result$mixed <- TRUE
    if (!apply || !all(bare)) next
    captions <- c(captions, blocks)
    for (i in seq_along(blocks)) {
      node <- nodes[[blocks[[i]]]]
      links <- xml2::xml_find_all(node, ".//w:hyperlink[@w:anchor]", .ns_ms)
      own <- links[grepl(whole, vapply(links, text_of, character(1)), ignore.case = TRUE)]
      marks <- c(if (length(own)) xml2::xml_attr(own[[1L]], "w:anchor", .ns_ms),
        xml2::xml_attr(xml2::xml_find_all(node, ".//w:bookmarkStart", .ns_ms),
                       "w:name", .ns_ms))
      marks <- marks[!is.na(marks)]
      known[marks] <- as.character(i)
      insert(node, attr(found, "match.length")[[i]], i)
      # Give the links a place to go: the export leaves them without one.
      exists <- length(own) && length(xml2::xml_find_all(document, sprintf(
        "//w:bookmarkStart[@w:name='%s']", gsub("'", "", marks[[1L]])), .ns_ms))
      if (length(own) && !exists) {
        ids <- suppressWarnings(as.integer(xml2::xml_attr(xml2::xml_find_all(
          document, "//w:bookmarkStart", .ns_ms), "w:id", .ns_ms)))
        id <- max(0L, ids, na.rm = TRUE) + 1L
        start <- xml2::read_xml(sprintf('<w:bookmarkStart xmlns:w="%s" w:id="%d"/>',
                                        .ns_ms[["w"]], id))
        xml2::xml_set_attr(start, "w:name", marks[[1L]], .ns_ms)
        end <- xml2::read_xml(sprintf('<w:bookmarkEnd xmlns:w="%s" w:id="%d"/>',
                                      .ns_ms[["w"]], id))
        xml2::xml_add_sibling(own[[1L]], start, .where = "before")
        xml2::xml_add_sibling(own[[1L]], end, .where = "after")
      }
    }
  }
  if (!length(captions)) return(result)
  mention <- paste0("(?<!supplementary )(?<!suplementaria )\\b(figure|figura|table|tabla|cuadro)\\b",
                    "(?!\\s*[a-z]?[0-9])")
  for (block in setdiff(order, captions)) {
    if (!identical(xml2::xml_name(nodes[[block]]), "p") ||
        roles[[block]] %in% c("reference", "figure_caption", "table_caption")) next
    for (link in xml2::xml_find_all(nodes[[block]], ".//w:hyperlink[@w:anchor]", .ns_ms)) {
      number <- known[xml2::xml_attr(link, "w:anchor", .ns_ms)]
      label <- text_of(link)
      if (is.na(number) || !grepl(whole, label, ignore.case = TRUE)) next
      insert(link, nchar(sub("\\s+$", "", label)), number)
      result$sequence <- c(result$sequence, paste(trimws(label), number))
    }
    left <- gregexpr(mention, text_of(nodes[[block]]), ignore.case = TRUE, perl = TRUE)[[1L]]
    # Lower-case words are ordinary text: "the table shows".
    if (left[[1L]] > 0L) result$unlinked <- result$unlinked + sum(grepl("^[A-Z]",
      substring(text_of(nodes[[block]]), left, left)))
  }
  result
}

#' Format a manuscript with a journal template
#'
#' Applies the styles, page setup, headers and footers of a journal's Word
#' template to a manuscript. Only the format changes: the text, tables,
#' figures, equations, links and notes are compared before and after, and an
#' error is raised if anything is missing. In-text citations and the wording of
#' references are not converted; set them in your reference manager first.
#'
#' @param manuscript Path to the author's `.docx` file.
#' @param template Path to the journal's Word template.
#' @param output Path of the `.docx` file to create.
#' @param parts Recognized parts from `read_manuscript()`, after any
#'   correction of the `role` column. Recognized automatically when `NULL`.
#' @param styles Optional named character vector that assigns template style
#'   names to roles, such as `c(body = "MDPI_3.1_text")`.
#' @param declarations_last Move funding, acknowledgments and similar
#'   statements placed before the introduction to just before the references.
#' @param objects_last Move tables and then figures, each with its caption and
#'   notes, to the end of the document, one per page.
#' @param number_captions Add the missing numbers to captions such as
#'   "Figure: ..." in order of appearance, and to every mention linked to them,
#'   as 'Google Docs' exports them. This is the only option that adds text.
#' @return Invisibly, a list with `output`, `counts` (text blocks, tables,
#'   pictures and equations kept) and `notices`, a data frame of localization
#'   keys and details that deserve attention before submission.
#' @export
#' @examples
#' example <- file.path(quipu_examples(), "invitation_letter.docx")
#' result <- format_manuscript(example, example, tempfile(fileext = ".docx"))
#' result$counts
format_manuscript <- function(manuscript, template, output, parts = NULL,
                              styles = NULL, declarations_last = FALSE,
                              objects_last = FALSE, number_captions = FALSE) {
  .validate_docx_output(output)
  if (!isTRUE(declarations_last) && !isFALSE(declarations_last) ||
      !isTRUE(objects_last) && !isFALSE(objects_last) ||
      !isTRUE(number_captions) && !isFALSE(number_captions)) abort_quipu("errors.manuscript_options_invalid")
  if (is.null(parts)) parts <- read_manuscript(manuscript)
  if (!is.data.frame(parts) || !all(c("block", "role") %in% names(parts)) ||
      anyNA(parts$block) || anyDuplicated(parts$block) ||
      any(!parts$role %in% .manuscript_roles)) {
    abort_quipu("errors.manuscript_parts_invalid")
  }
  directory <- .ms_unpack(manuscript)
  template_directory <- .ms_unpack(template)
  on.exit(unlink(c(directory, template_directory), recursive = TRUE), add = TRUE)
  information <- .ms_read_template(template_directory)
  choices <- information$roles
  if (length(styles)) {
    known <- information$styles[information$styles$type %in% "paragraph", ]
    if (is.null(names(styles)) || any(!names(styles) %in% names(choices)) ||
        any(!styles %in% known$name)) {
      abort_quipu("errors.manuscript_style_unknown")
    }
    for (role in names(styles)) {
      id <- known$id[match(styles[[role]], known$name)]
      if (!identical(id, choices[[role]][["style"]]))
        choices[[role]] <- c(style = id, paragraph = "", run = "", origin = "user")
    }
  }
  # A shared back-matter style needs bold to tell headings from text.
  if (identical(choices$back_heading[c("style", "paragraph", "run")],
                choices$back_text[c("style", "paragraph", "run")])) {
    choices$back_heading[["run"]] <- paste0("<w:b/>", gsub("<w:b/>", "",
      choices$back_heading[["run"]], fixed = TRUE))
    choices$back_heading[["paragraph"]] <- paste0("<w:keepNext/>", gsub(
      "<w:keepNext/>", "", choices$back_heading[["paragraph"]], fixed = TRUE))
  }

  document_path <- file.path(directory, "word", "document.xml")
  document <- xml2::read_xml(document_path)
  nodes <- .ms_body_nodes(document)
  if (any(!parts$block %in% seq_along(nodes)))
    abort_quipu("errors.manuscript_parts_invalid")
  kinds <- xml2::xml_name(nodes)
  roles <- rep("empty", length(nodes))
  roles[!kinds %in% c("p", "tbl")] <- "keep"
  roles[parts$block] <- parts$role
  kept <- which(!roles %in% c("empty", "exclude", "keep"))
  if (!length(kept)) abort_quipu("errors.manuscript_empty")
  # Bookmarks outside paragraphs stay only within the article.
  kept <- sort(c(kept, which(roles == "keep" & seq_along(nodes) < max(kept))))
  numbered <- .ms_number_captions(document, nodes, roles, kept, number_captions)
  before <- .ms_inventory(nodes[kept])
  # Links to working files that readers and reviewers may be unable to open.
  link_ids <- unlist(lapply(nodes[kept], function(node) xml2::xml_attr(
    xml2::xml_find_all(node, ".//w:hyperlink[@r:id]", .ns_ms), "r:id", .ns_ms)))
  link_file <- file.path(directory, "word", "_rels", "document.xml.rels")
  targets <- if (length(link_ids) && file.exists(link_file)) {
    links <- xml2::xml_children(xml2::read_xml(link_file))
    xml2::xml_attr(links, "Target")[xml2::xml_attr(links, "Id") %in% link_ids]
  } else character()
  private_links <- length(unique(grep(
    "//(docs|drive)[.]google[.]com|sharepoint[.]com|1drv[.]ms|dropbox[.]com",
    targets, value = TRUE, ignore.case = TRUE)))

  # Orientation of each block, from the section that contains it.
  breaks <- xml2::xml_find_first(nodes, "w:pPr/w:sectPr", .ns_ms)
  break_at <- which(!is.na(xml2::xml_name(breaks)))
  final <- xml2::xml_find_first(document, "/w:document/w:body/w:sectPr", .ns_ms)
  is_wide <- function(section) {
    size <- xml2::xml_find_first(section, "w:pgSz", .ns_ms)
    width <- suppressWarnings(as.numeric(xml2::xml_attr(size, "w")))
    height <- suppressWarnings(as.numeric(xml2::xml_attr(size, "h")))
    isTRUE(width > height)
  }
  wide_sections <- c(vapply(break_at, function(i) is_wide(breaks[[i]]),
                            logical(1)), is_wide(final))
  wide <- wide_sections[findInterval(seq_along(nodes) - 1L, break_at) + 1L]

  order <- kept
  statement_roles <- c("back_heading", "back_text")
  introduction <- which(roles %in% c("heading1", "body"))
  introduction <- if (length(introduction)) introduction[[1L]] else 0L
  early <- kept[roles[kept] %in% statement_roles & kept < introduction]
  heading <- which(roles == "reference_heading")
  if (declarations_last && length(early)) {
    rest <- setdiff(kept, early)
    position <- if (length(heading)) match(heading[[1L]], rest) - 1L else length(rest)
    order <- append(rest, early, after = position)
    wide[early] <- FALSE
  }
  new_page <- integer()
  if (objects_last) {
    groups <- .ms_object_groups(order, roles, parts)
    moved <- unlist(groups, use.names = FALSE)
    if (length(moved)) {
      order <- c(setdiff(order, moved), moved)
      wide[setdiff(order, moved)] <- FALSE
      new_page <- vapply(groups, `[[`, integer(1), 1L)
    }
  }

  # Package bookkeeping ---------------------------------------------------
  relations_path <- file.path(directory, "word", "_rels", "document.xml.rels")
  relations <- if (file.exists(relations_path)) .ms_read_text(relations_path) else
    paste0('<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships ',
      'xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
      "</Relationships>")
  if (!grepl("</Relationships>", relations, fixed = TRUE))
    relations <- sub("/>\\s*$", "></Relationships>", relations)
  types_path <- file.path(directory, "[Content_Types].xml")
  types <- .ms_read_text(types_path)
  counter <- 0L
  add_part <- function(name, relation, content_type) {
    counter <<- counter + 1L
    id <- paste0("rIdQuipuJournal", counter)
    relations <<- .ms_insert_before(relations, "</Relationships>", sprintf(
      paste0('<Relationship Id="%s" Type="http://schemas.openxmlformats.org/',
             'officeDocument/2006/relationships/%s" Target="%s"/>'),
      id, relation, name))
    types <<- .ms_insert_before(types, "</Types>", sprintf(
      '<Override PartName="/word/%s" ContentType="%s"/>', name, content_type))
    id
  }
  add_extension <- function(extension) {
    if (grepl(sprintf('Extension="%s"', extension), types, ignore.case = TRUE)) return()
    mime <- c(png = "image/png", jpg = "image/jpeg", jpeg = "image/jpeg",
      gif = "image/gif", emf = "image/x-emf", wmf = "image/x-wmf",
      tif = "image/tiff", tiff = "image/tiff", svg = "image/svg+xml",
      bmp = "image/bmp")[extension]
    if (is.na(mime)) mime <- "application/octet-stream"
    types <<- sub("(<Types[^>]*>)", sprintf(
      '\\1<Default Extension="%s" ContentType="%s"/>', extension, mime), types)
  }
  # Remove the author's headers and footers from the package.
  old <- list.files(file.path(directory, "word"), "^(header|footer)[0-9]*\\.xml$")
  for (name in old) {
    relations <- gsub(sprintf('<Relationship [^>]*Target="(/word/)?%s"[^>]*/>', name),
                      "", relations)
    types <- gsub(sprintf('<Override [^>]*PartName="/word/%s"[^>]*/>', name), "", types)
    unlink(c(file.path(directory, "word", name),
             file.path(directory, "word", "_rels", paste0(name, ".rels"))))
  }
  if (!file.exists(file.path(directory, "word", "styles.xml"))) {
    add_part("styles.xml", "styles",
      "application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml")
  }
  installed <- .ms_install_styles(directory, template_directory, information,
                                  choices, document)
  .ms_install_numbering(directory, template_directory, add_part)
  headers <- .ms_install_headers(directory, template_directory,
    information$section, add_part, add_extension)
  theme <- file.path(template_directory, "word", "theme", "theme1.xml")
  if (file.exists(theme)) {
    dir.create(file.path(directory, "word", "theme"), showWarnings = FALSE)
    if (!file.exists(file.path(directory, "word", "theme", "theme1.xml")))
      add_part("theme/theme1.xml", "theme",
        "application/vnd.openxmlformats-officedocument.theme+xml")
    file.copy(theme, file.path(directory, "word", "theme", "theme1.xml"),
              overwrite = TRUE)
  }
  settings <- file.path(directory, "word", "settings.xml")
  template_settings <- file.path(template_directory, "word", "settings.xml")
  if (file.exists(settings)) {
    text <- gsub("<w:evenAndOddHeaders[^>]*/>", "", .ms_read_text(settings))
    if (file.exists(template_settings) &&
        grepl("<w:evenAndOddHeaders", .ms_read_text(template_settings), fixed = TRUE)) {
      # Schema order: this flag goes before characterSpacingControl/compat.
      marker <- c("<w:drawingGridHorizontalSpacing", "<w:characterSpacingControl",
                  "<w:footnotePr", "<w:endnotePr", "<w:compat", "<w:rsids", "<m:mathPr",
                  "<w:themeFontLang", "<w:clrSchemeMapping", "</w:settings>")
      found <- marker[vapply(marker, grepl, logical(1), x = text, fixed = TRUE)]
      if (length(found))
        text <- .ms_insert_before(text, found[[1L]], "<w:evenAndOddHeaders/>")
    }
    .ms_write_text(text, settings)
  }

  # Rewrite each block ----------------------------------------------------
  page <- .ms_page(information$section)
  text_width <- page$width - page$left - page$right
  text_height <- page$height - page$top - page$bottom
  wide_width <- page$height - page$left - page$right
  wide_height <- page$width - page$top - page$bottom
  style_table <- .ms_styles(directory)
  indent <- function(role, side) {
    value <- suppressWarnings(as.numeric(.ms_style_value(
      style_table, installed$roles[[role]], side)))
    if (is.finite(value)) max(0, value) else 0
  }
  text_roles <- setdiff(intersect(.manuscript_roles, names(installed$roles)), "table")
  space <- function(role, side) {
    value <- suppressWarnings(as.numeric(.ms_style_value(
      style_table, installed$roles[[role]], side)))
    if (is.finite(value)) value else 0
  }
  used_width <- vapply(stats::setNames(text_roles, text_roles), function(role)
    indent(role, "left") + indent(role, "right"), numeric(1))
  body_indent <- indent("body", "left")
  table_body <- if (!is.null(choices$table_body)) installed$roles[["table_body"]] else ""
  highlighted <- FALSE
  flat_roles <- c("title", "authors", "affiliation", "correspondence",
    "abstract_heading", "abstract", "heading1", "heading2", "heading3",
    "figure_caption", "table_caption", "table_note", "back_heading",
    "reference_heading", "reference")
  xml <- character(length(order))
  for (position in seq_along(order)) {
    i <- order[[position]]
    node <- nodes[[i]]
    role <- roles[[i]]
    if (role == "keep") { xml[[position]] <- .ms_xml(node); next }
    available <- if (wide[[i]]) wide_width else text_width
    limit <- 0.9 * if (wide[[i]]) wide_height else text_height
    if (!highlighted) highlighted <- length(xml2::xml_find_all(
      node, ".//w:rPr/w:highlight", .ns_ms)) > 0L
    if (kinds[[i]] == "tbl") {
      .ms_fit_table(node, installed$tables, table_body, available, body_indent,
                    information$ruled_tables)
      .ms_fit_pictures(node, available * 635, limit * 635)
      xml[[position]] <- paste0(if (i %in% new_page) paste0(
        '<w:p><w:pPr><w:pageBreakBefore/><w:spacing w:before="0" w:after="0" ',
        'w:line="20" w:lineRule="exact"/></w:pPr></w:p>'), .ms_xml(node))
      next
    }
    if (role == "table") role <- "body"
    runs <- xml2::xml_find_all(node, ".//w:r[w:t]", .ns_ms)
    runs <- runs[nzchar(trimws(xml2::xml_text(runs)))]
    all_on <- function(tag) length(runs) > 0L && all(!is.na(xml2::xml_name(
      xml2::xml_find_first(runs, sprintf(
        "w:rPr/w:%s[not(@w:val='0' or @w:val='false')]", tag), .ns_ms))))
    flat <- role %in% flat_roles
    flat_bold <- flat && all_on("b")
    flat_italic <- flat && all_on("i")
    .ms_clean_runs(node, flat_bold, flat_italic)
    if (role %in% information$bold_label) .ms_embolden_label(node)
    breaks_in_text <- xml2::xml_find_all(node,
      ".//w:br[@w:type='page' or @w:type='column'] | .//w:lastRenderedPageBreak", .ns_ms)
    if (length(breaks_in_text)) xml2::xml_remove(breaks_in_text)
    settings_node <- xml2::xml_find_first(node, "w:pPr", .ns_ms)
    numbering <- if (role == "list_item") xml2::xml_find_first(
      settings_node, "w:numPr", .ns_ms) else NULL
    numbering <- if (is.null(numbering) || is.na(xml2::xml_name(numbering))) ""
      else .ms_xml(numbering)
    if (!is.na(xml2::xml_name(settings_node))) xml2::xml_remove(settings_node)
    column <- if (role %in% names(used_width)) used_width[[role]] else 0
    .ms_fit_pictures(node, (available - column) * 635, limit * 635)
    # Keep some distance between a table and the text around it.
    beside <- function(step) {
      other <- position + step
      other >= 1L && other <= length(order) && kinds[[order[[other]]]] == "tbl"
    }
    gap <- paste0(
      if (beside(-1L) && role != "table_note" && space(role, "before") < 160)
        ' w:before="160"',
      if (beside(1L) && space(role, "after") < 80) ' w:after="80"',
      collapse = "")
    if (nzchar(gap)) gap <- paste0("<w:spacing", gap, "/>")
    # A heading, a figure or a table title never stays alone on its page.
    following <- if (position < length(order)) order[[position + 1L]]
    keep_next <- length(following) && !following %in% new_page &&
      (role %in% c("abstract_heading", "heading1", "heading2", "heading3",
                   "back_heading", "reference_heading") ||
       role == "figure" && roles[[following]] == "figure_caption" ||
       role == "table_caption" && kinds[[following]] == "tbl")
    # Displayed equations are centered unless the journal shows another format
    # or a tab separates the equation from its number.
    centered <- role == "equation" &&
      identical(choices$equation[["origin"]], "fallback") &&
      !length(xml2::xml_find_all(node, ".//w:tab", .ns_ms))
    properties <- paste0('<w:pPr><w:pStyle w:val="',
      .ms_escape(installed$roles[[role]]), '"/>',
      if (keep_next) "<w:keepNext/>",
      if (i %in% new_page) "<w:pageBreakBefore/>", numbering, gap,
      if (centered) '<w:ind w:left="0" w:right="0" w:firstLine="0"/><w:jc w:val="center"/>',
      "</w:pPr>")
    text <- .ms_xml(node)
    xml[[position]] <- if (grepl("^<w:p[^>]*/>$", text))
      paste0(sub("/>$", ">", text), properties, "</w:p>")
      else sub("^(<w:p(?: [^>]*)?>)", paste0("\\1", gsub("\\", "\\\\", properties,
        fixed = TRUE)), text, perl = TRUE)
  }

  # Section breaks only where the page orientation changes.
  orientation <- wide[order]
  last <- length(order)
  first_section <- TRUE
  body <- character()
  for (position in seq_len(last)) {
    body <- c(body, xml[[position]])
    if (position < last && orientation[[position]] != orientation[[position + 1L]]) {
      body <- c(body, paste0('<w:p><w:pPr><w:spacing w:before="0" w:after="0" ',
        'w:line="20" w:lineRule="exact"/>', .ms_section_xml(information$section, headers,
          orientation[[position]], first_section), "</w:pPr></w:p>"))
      first_section <- FALSE
    }
  }
  body <- c(body, .ms_section_xml(information$section, headers,
                                  orientation[[last]], first_section))
  original <- .ms_read_text(document_path)
  start <- regexpr("<w:body>", original, fixed = TRUE)
  if (start < 0L) abort_quipu("errors.manuscript_format_failed")
  .ms_write_text(paste0(substr(original, 1L, start + 7L),
    paste(body, collapse = ""), "</w:body></w:document>"), document_path)
  .ms_write_text(relations, relations_path)
  .ms_write_text(types, types_path)

  # Notes and comments refer to the author's styles; map them by name.
  for (part in file.path(directory, "word",
                         c("footnotes.xml", "endnotes.xml", "comments.xml"))) {
    if (!file.exists(part)) next
    text <- gsub("<w:(pStyle|rStyle) [^>]*/>", "", .ms_read_text(part))
    text <- gsub("<w:(rFonts|sz|szCs|color) [^>]*/>", "", text)
    note <- information$styles$id[information$styles$name %in%
      sub("s?[.]xml$", " text", basename(part))]
    if (length(note)) text <- gsub("<w:p( [^>]*)?>(<w:pPr>)?", paste0(
      "<w:p\\1><w:pPr><w:pStyle w:val=\"", note[[1L]], "\"/>\\2"), text)
    text <- gsub("(<w:pPr><w:pStyle [^>]*/>)<w:pPr>", "\\1", text)
    if (length(note)) text <- .ms_close_note_properties(text)
    .ms_write_text(text, part)
  }

  # Verify before publishing the file.
  check <- tryCatch(xml2::read_xml(document_path), error = function(error) NULL)
  if (is.null(check)) abort_quipu("errors.manuscript_format_failed")
  after <- .ms_inventory(xml2::xml_find_all(check,
    "/w:document/w:body/*[not(self::w:sectPr)]", .ns_ms))
  if (!identical(before, after)) abort_quipu("errors.manuscript_content_changed")

  dir.create(dirname(output), showWarnings = FALSE, recursive = TRUE)
  output <- file.path(normalizePath(dirname(output), winslash = "/",
                                    mustWork = TRUE), basename(output))
  files <- list.files(directory, recursive = TRUE, all.files = TRUE)
  files <- c("[Content_Types].xml", setdiff(files, "[Content_Types].xml"))
  temporary <- tempfile("quipu_manuscript_", fileext = ".docx")
  on.exit(unlink(temporary), add = TRUE)
  zip::zip(temporary, files = files, root = directory, mode = "mirror")
  if (!isTRUE(file.copy(temporary, output, overwrite = TRUE)))
    abort_quipu("errors.manuscript_format_failed")

  header_files <- list.files(file.path(directory, "word"),
                             "^quipu_journal_.*[.]xml$", full.names = TRUE)
  header_text <- vapply(header_files, function(path)
    .ms_node_text(xml2::read_xml(path)), character(1))
  notices <- .ms_notices(parts, information, installed, style_table,
                         highlighted, length(early) > 0L && !declarations_last,
                         header_text, numbered, number_captions,
                         private_links)
  invisible(list(output = output, counts = c(text = length(after$text),
    tables = after$tables, pictures = after$pictures,
    equations = after$equations), notices = notices))
}

# Paragraphs that had no properties need their new w:pPr closed.
.ms_close_note_properties <- function(text) {
  gsub("(<w:p(?: [^>]*)?><w:pPr><w:pStyle [^>]*/>)(?=<w:(r|hyperlink|bookmarkStart|bookmarkEnd|proofErr|ins|del)\\b|</w:p>)",
       "\\1</w:pPr>", text, perl = TRUE)
}

# Points to check before submission, as localization keys plus one detail.
.ms_notices <- function(parts, information, installed, styles, highlighted,
                        declarations_first, header_text = character(),
                        captions = NULL, number_captions = FALSE,
                        private_links = 0L) {
  keys <- details <- character()
  add <- function(key, detail = "") {
    keys <<- c(keys, paste0("messages.manuscript_", key))
    details <<- c(details, detail)
  }
  present <- unique(parts$role)
  equivalent <- function(role) role %in% present
  missing <- .ms_required[!vapply(.ms_required, equivalent, logical(1))]
  if (length(missing)) add("missing_parts", paste(missing, collapse = ","))
  own <- unique(vapply(parts$text[parts$role %in% c("back_heading", "back_text")],
                       .ms_statement_type, character(1)))
  requested <- setdiff(intersect(information$statements,
    c("acknowledgments", "funding", "data", "contributions", "conflict", "ethics")), own)
  if (length(requested)) add("missing_statements", paste(requested, collapse = ","))
  if (declarations_first) add("declarations_first")
  if (isTRUE(captions$mixed)) add("unnumbered_mixed")
  else if (!number_captions && isTRUE(captions$missing > 0L))
    add("unnumbered", as.character(captions$missing))
  if (isTRUE(captions$unlinked > 0L))
    add("unlinked_mentions", as.character(captions$unlinked))
  first <- unique(captions$sequence)
  for (label in unique(sub(" [0-9]+$", "", first))) {
    cited <- first[sub(" [0-9]+$", "", first) == label]
    if (is.unsorted(as.integer(sub("^.* ", "", cited))))
      add("citation_order", paste(cited, collapse = ", "))
  }
  numbered <- vapply(c("heading1", "heading2"), function(role) {
    id <- installed$roles[[role]]
    seen <- character()
    while (!is.na(id) && !id %in% seen) {
      seen <- c(seen, id)
      row <- match(id, styles$id)
      if (is.na(row)) break
      if (styles$numbered[[row]]) return(TRUE)
      id <- styles$based[[row]]
    }
    FALSE
  }, logical(1))
  typed <- any(grepl("^\\d+(\\.\\d+)*[.)]?\\s", parts$text[
    parts$role %in% c("heading1", "heading2")]))
  if (any(numbered) && typed) add("double_numbering")
  if (information$columns > 1L) add("single_column", as.character(information$columns))
  if (any(grepl(paste0("\\[[^]]{4,}\\]|(first|last|sur) ?name|running (title|head)|",
      "short title|apellido|t[i\u00ed]tulo (corto|resumido)|et al"), header_text,
      ignore.case = TRUE))) add("header_placeholder")
  if (highlighted) add("highlight_removed")
  if (isTRUE(attr(parts, "tracked_changes"))) add("tracked_changes")
  if (isTRUE(attr(parts, "comments"))) add("comments")
  drafts <- sum(!parts$role %in% c("exclude", "reference", "table") &
    grepl(.ms_draft_pattern, parts$text, ignore.case = TRUE, perl = TRUE))
  if (drafts) add("draft_notes", as.character(drafts))
  if (private_links > 0L) add("private_links", as.character(private_links))
  if (any(parts$role == "exclude"))
    add("excluded", as.character(sum(parts$role == "exclude")))
  if (any(parts$role == "reference")) add("references")
  data.frame(key = keys, detail = details, stringsAsFactors = FALSE)
}
