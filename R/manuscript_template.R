# Learn how a journal formats each part from its own Word template.
# Templates range from one named style per part to plain paragraphs with
# direct formatting; both are reduced to one paragraph style per role.

.journal_role_names <- list(
  title = c("title", "articletitle", "papertitle", "titulo", "maintitle", "manuscripttitle"),
  authors = c("authors", "author", "authornames", "authorname", "authorlist", "autores", "autor"),
  affiliation = c("affiliation", "affiliations", "afiliacion", "afiliaciones", "address", "authoraffiliation", "authoraffiliations"),
  correspondence = c("correspondence", "corresponding", "correspondingauthor"),
  abstract_heading = c("abstracttitle", "abstractheading", "abstracthead"),
  abstract = c("abstract", "abstracttext", "resumen"),
  keywords = c("keywords", "keyword", "palabrasclave", "indexterms"),
  heading1 = c("heading1", "h1", "head1", "titulo1", "sectiontitle"),
  heading2 = c("heading2", "h2", "head2", "titulo2", "subsectiontitle"),
  heading3 = c("heading3", "h3", "head3", "titulo3"),
  body = c("text", "paratext", "maintext", "bodytext", "paragraph", "articletext"),
  list_item = c("bullet", "listbullet", "bulletedlist", "listparagraph"),
  equation = c("equation", "displayequation", "ecuacion"),
  figure = c("figure", "figura", "graphic"),
  figure_caption = c("figurecaption", "figurelegend", "figcaption", "figurecaptions", "piedefigura"),
  table_caption = c("tablecaption", "tabletitle", "tablehead", "titulodetabla"),
  table_note = c("tablefooter", "tablefootnote", "tablenote", "tablenotes"),
  back_heading = c("acktitle", "acknowledgmenttitle", "backmatterheading"),
  back_text = c("backmatter", "ack", "acknowledgments", "acknowledgements"),
  reference_heading = c("bibtitle", "referencesheading", "referencehead", "referencestitle"),
  reference = c("references", "reference", "bibreference", "bibliography", "bibitem", "referencias"),
  table_body = c("tablebody", "tabletext", "tablecell", "tablecontent")
)

# Roles borrowed when a template does not show how to format a part.
.journal_role_fallback <- c(
  title = "heading1", authors = "body", affiliation = "body",
  correspondence = "affiliation", abstract_heading = "heading1",
  abstract = "body", keywords = "abstract", heading2 = "heading1",
  heading3 = "heading2", list_item = "body", equation = "body",
  figure = "", figure_caption = "body", table_caption = "figure_caption",
  table_note = "body", back_heading = "heading1", back_text = "body",
  reference_heading = "heading1", reference = "body", other = "body"
)

.ms_style_key <- function(name) {
  name <- tolower(iconv(name, to = "ASCII//TRANSLIT", sub = ""))
  name <- sub("^[a-z]+_?\\d+(\\.\\d+)+_", "", name)
  gsub("[^a-z0-9]", "", name)
}

.ms_xml <- function(node) {
  as.character(node, options = "no_declaration")
}

# Keep only plain w: formatting; extension namespaces may be undeclared.
.ms_property_xml <- function(node, drop = character()) {
  if (is.na(xml2::xml_name(node))) return("")
  children <- xml2::xml_find_all(node, "w:*", .ns_ms)
  children <- children[!xml2::xml_name(children) %in% drop]
  if (!length(children)) return("")
  xml <- vapply(seq_along(children), function(i) .ms_xml(children[[i]]),
                character(1))
  paste(gsub(" xmlns:[A-Za-z0-9]+=\"[^\"]*\"", "", xml), collapse = "")
}

# Dominant direct formatting of the example paragraphs for one role.
# Longer paragraphs weigh more, so short remarks do not decide the format.
# Headings are counted instead, preferring the bold and larger ones.
.ms_example <- function(nodes, ids, heading = FALSE) {
  properties <- lapply(seq_along(nodes), function(i) {
    node <- nodes[[i]]
    runs <- xml2::xml_find_all(node, ".//w:r[w:t]", .ns_ms)
    lengths <- nchar(xml2::xml_text(runs))
    run <- if (length(runs)) xml2::xml_find_first(
      runs[[which.max(lengths)]], "w:rPr", .ns_ms) else NULL
    c(paragraph = .ms_property_xml(xml2::xml_find_first(node, "w:pPr", .ns_ms),
        c("pStyle", "rPr", "sectPr", "numPr", "pageBreakBefore", "framePr",
          "pPrChange", "outlineLvl", "cnfStyle", "divId", "tabs", "autoSpaceDE",
          "autoSpaceDN", "adjustRightInd", "snapToGrid")),
      run = if (is.null(run)) "" else .ms_property_xml(run,
        c("rStyle", "lang", "vertAlign", "highlight", "noProof", "rPrChange",
          "ins", "del", "webHidden", "vanish", "rtl", "shd", "kern", "spacing")))
  })
  keys <- vapply(seq_along(properties), function(i)
    paste(c(ids[[i]], properties[[i]]), collapse = "\r"), character(1))
  weight <- pmin(600, 40 + nchar(vapply(seq_along(nodes), function(i)
    .ms_node_text(nodes[[i]]), character(1))))
  if (heading) {
    size <- suppressWarnings(as.numeric(sub(".*<w:sz w:val=\"([0-9]+)\".*", "\\1",
      vapply(properties, `[[`, character(1), "run"))))
    size[is.na(size)] <- 0
    weight <- 1 + 0.5 * grepl("<w:b/>", keys, fixed = TRUE) + size / 1000
  }
  best <- match(names(which.max(tapply(weight, factor(keys, unique(keys)), sum))), keys)
  c(style = ids[[best]], properties[[best]])
}

# Example text is often gray or emphasized because it holds instructions.
.ms_tidy_example <- function(role, example) {
  headings <- c("title", "abstract_heading", "heading1", "heading2", "heading3",
                "back_heading", "reference_heading")
  color <- if (role %in% headings) paste0(
    "<w:color [^>]*(w:val=\"([0-9A-Fa-f]{2})\\2\\2\"|themeColor=\"background)[^>]*/>")
    else "<w:color [^>]*/>"
  example[["run"]] <- gsub(color, "", example[["run"]], perl = TRUE)
  if (!role %in% c(headings, "authors", "figure_caption", "table_caption"))
    example[["run"]] <- gsub("<w:(b|bCs|i|iCs|u)( [^>]*)?/>", "",
                             example[["run"]], perl = TRUE)
  if (role %in% headings && !grepl("<w:keepNext", example[["paragraph"]], fixed = TRUE))
    example[["paragraph"]] <- paste0("<w:keepNext/>", example[["paragraph"]])
  example
}

# Direct formatting that the journal adds on top of one of its named styles.
.ms_style_example <- function(role, nodes, id) {
  example <- .ms_tidy_example(role, .ms_example(nodes,
    rep(id, length(nodes)), role == "title" || grepl("heading", role)))
  pick <- function(xml, tags) {
    found <- regmatches(xml, gregexpr(paste0("<w:(", paste(tags, collapse = "|"),
      ")( [^>]*)?/>"), xml))[[1L]]
    paste(found, collapse = "")
  }
  heading <- grepl("heading", role) || role == "title"
  c(style = id, paragraph = pick(example[["paragraph"]], c("spacing", "ind", "jc")),
    run = pick(example[["run"]], c("rFonts", if (heading) c("b", "bCs", "i", "iCs",
      "caps", "smallCaps"), "sz", "szCs")))
}

# Set attributes of <w:spacing> inside stored paragraph properties, keeping
# the schema order (spacing precedes ind, contextualSpacing and jc).
.ms_set_spacing <- function(xml, ...) {
  values <- c(...)
  tag <- regmatches(xml, regexpr("<w:spacing [^>]*/>", xml))
  new <- if (length(tag)) tag else "<w:spacing />"
  for (name in names(values)) {
    new <- gsub(sprintf(" w:%s(Lines|Autospacing)?=\"[^\"]*\"", name), "", new)
    new <- sub(" */>$", sprintf(" w:%s=\"%d\"/>", name, as.integer(values[[name]])), new)
  }
  if (length(tag)) return(sub(tag, new, xml, fixed = TRUE))
  later <- regexpr("<w:(ind|contextualSpacing|mirrorIndents|jc|textAlignment)\\b", xml)
  if (later < 0L) return(paste0(xml, new))
  paste0(substr(xml, 1L, later - 1L), new, substring(xml, later))
}

# Many templates separate parts with empty lines. The manuscript's own empty
# lines are dropped, so that distance becomes part of the style.
.ms_blank_space <- function(features, instruction, rows) {
  empty <- !nzchar(trimws(features$text)) & features$kind == "p" & !instruction &
    !features$role %in% c("figure", "equation")
  count <- function(row, step) {
    blanks <- 0L
    row <- row + step
    while (row >= 1L && row <= nrow(features) && (empty[[row]] || instruction[[row]])) {
      blanks <- blanks + empty[[row]]
      row <- row + step
    }
    if (row < 1L || row > nrow(features)) 0L else min(2L, blanks)
  }
  c(before = floor(stats::median(vapply(rows, count, numeric(1), step = -1L))),
    after = floor(stats::median(vapply(rows, count, numeric(1), step = 1L))))
}

# TRUE when "Table 1." or "Keywords:" is bold and the rest of the text is not.
.ms_bold_label <- function(nodes) {
  any(vapply(seq_along(nodes), function(i) {
    runs <- xml2::xml_find_all(nodes[[i]], ".//w:r[w:t]", .ns_ms)
    runs <- runs[nzchar(trimws(xml2::xml_text(runs)))]
    if (length(runs) < 2L) return(FALSE)
    bold <- !is.na(xml2::xml_name(xml2::xml_find_first(
      runs, "w:rPr/w:b[not(@w:val='0' or @w:val='false')]", .ns_ms)))
    bold[[1L]] && !bold[[length(bold)]]
  }, logical(1)))
}

# TRUE when the example tables of the journal have horizontal rules only.
.ms_ruled_tables <- function(document, directory) {
  tables <- xml2::xml_find_all(document, "/w:document/w:body/w:tbl[count(w:tr)>1]", .ns_ms)
  path <- file.path(directory, "word", "styles.xml")
  styles <- if (file.exists(path)) xml2::read_xml(path)
  visible <- function(node, edges) {
    found <- xml2::xml_find_all(node, paste0(".//w:tcBorders/w:", edges,
      " | .//w:tblBorders/w:", edges, collapse = " | "), .ns_ms)
    any(!xml2::xml_attr(found, "val") %in% c("nil", "none", NA))
  }
  ruled <- vapply(seq_along(tables), function(i) {
    table <- tables[[i]]
    if (length(xml2::xml_find_all(table, "w:tr[1]/w:tc", .ns_ms)) < 2L) return(NA)
    id <- xml2::xml_attr(xml2::xml_find_first(table, "w:tblPr/w:tblStyle", .ns_ms), "val")
    sources <- list(table)
    if (!is.na(id) && !is.null(styles)) {
      style <- xml2::xml_find_first(styles, sprintf(
        "/w:styles/w:style[@w:styleId='%s']", gsub("'", "", id)), .ns_ms)
      own <- xml2::xml_find_first(table, "w:tblPr/w:tblBorders", .ns_ms)
      if (!is.na(xml2::xml_name(style)) && is.na(xml2::xml_name(own)))
        sources <- c(sources, list(style))
    }
    horizontal <- any(vapply(sources, visible, logical(1), c("top", "bottom", "insideH")))
    vertical <- any(vapply(sources, visible, logical(1),
                           c("left", "right", "start", "end", "insideV")))
    if (!horizontal && !vertical) NA else horizontal && !vertical
  }, logical(1))
  ruled <- ruled[!is.na(ruled)]
  length(ruled) > 0L && mean(ruled) > 0.5
}

.ms_read_template <- function(directory) {
  document <- xml2::read_xml(file.path(directory, "word", "document.xml"))
  styles <- .ms_styles(directory)
  paragraph_styles <- styles[styles$type %in% "paragraph" & nzchar(styles$id), ,
                             drop = FALSE]
  if (!nrow(paragraph_styles)) abort_quipu("errors.manuscript_template_invalid")
  features <- .ms_features(document, styles)
  # Bracketed text and notes are instructions, not examples of a part.
  instruction <- grepl("^(\\[|NOTE\\b)", features$text)
  sample <- features
  sample$text[instruction] <- ""
  sample <- .ms_classify(sample)
  nodes <- .ms_body_nodes(document)
  default <- paragraph_styles$id[paragraph_styles$default]
  default <- if (length(default)) default[[1L]] else paragraph_styles$id[[1L]]
  used_ids <- function(xpath) unique(xml2::xml_attr(
    xml2::xml_find_all(document, xpath, .ns_ms), "val"))
  used <- used_ids("//w:pStyle")
  keys <- .ms_style_key(paragraph_styles$name)
  resolved <- shown <- list()
  own_style <- xml2::xml_attr(xml2::xml_find_first(nodes, "w:pPr/w:pStyle", .ns_ms), "val")
  for (role in names(.journal_role_names)) {
    heading <- role %in% c("heading1", "heading2", "heading3")
    match_id <- paragraph_styles$id[
      match(.journal_role_names[[role]], keys, nomatch = 0L)]
    # Word lists many built-in styles that the journal never uses.
    match_id <- if (heading) c(intersect(match_id, used), match_id)
      else intersect(match_id, used)
    if (length(match_id)) {
      examples <- which(own_style %in% match_id[[1L]] & nzchar(features$text) &
                          !grepl("^NOTE\\b", features$text))
      if (role == "table_body") examples <- integer()
      choice <- if (length(examples))
        .ms_style_example(role, nodes[examples], match_id[[1L]])
        else c(style = match_id[[1L]], paragraph = "", run = "")
      resolved[[role]] <- c(choice, origin = "style")
      shown[[role]] <- examples
      next
    }
    rows <- which(sample$role == role & sample$kind == "p" &
      (nzchar(sample$text) | role %in% c("figure", "equation")) & !instruction &
      seq_len(nrow(sample)) <= attr(sample, "article_end"))
    if (role %in% c("body", "back_text")) {
      # In instruction-only templates the bracketed text shows the body format.
      first <- which(sample$role == "heading1")
      first <- if (length(first)) first[[1L]] else 0L
      described <- which(instruction & nchar(features$text) > 80L &
                           seq_along(instruction) > first)
      rows <- if (role == "body") sort(union(rows[rows > first], described))
        else if (length(rows)) rows else described
      if (!length(rows)) rows <- which(instruction)
    }
    if (!length(rows)) next
    ids <- xml2::xml_attr(xml2::xml_find_first(nodes[rows],
      "w:pPr/w:pStyle", .ns_ms), "val")
    ids[is.na(ids) | !ids %in% paragraph_styles$id] <- default
    resolved[[role]] <- .ms_tidy_example(role,
      c(.ms_example(nodes[rows], ids, role == "title" || grepl("heading", role)),
        origin = "example"))
    shown[[role]] <- rows
  }
  headings <- c("heading1", "heading2", "heading3", "back_heading", "reference_heading")
  spaced <- c("title", "authors", "affiliation", "abstract_heading", "abstract",
              "keywords", "figure", "table_caption", headings)
  for (role in intersect(names(shown), spaced)) {
    if (!length(shown[[role]])) next
    blank <- .ms_blank_space(sample, instruction, shown[[role]])
    if (!role %in% headings) blank[["after"]] <- 0
    if (role == "title") blank[["before"]] <- 0
    blank <- blank[blank >= 1]
    if (!length(blank)) next
    xml <- resolved[[role]][["paragraph"]]
    number <- function(name) {
      found <- regmatches(xml, regexpr(sprintf("<w:spacing [^>]*w:%s=\"[0-9]+", name), xml))
      if (length(found)) as.numeric(sub(".*\"", "", found)) else 0
    }
    line <- if (grepl("w:lineRule=\"(exact|atLeast)", xml)) 240 else max(240, number("line"))
    values <- vapply(names(blank), function(name)
      number(name) + blank[[name]] * line, numeric(1))
    resolved[[role]][["paragraph"]] <- .ms_set_spacing(xml, values)
  }
  if (is.null(resolved$body))
    resolved$body <- c(style = default, paragraph = "", run = "",
                       origin = "fallback")
  if (is.null(resolved$heading1))
    resolved$heading1 <- c(style = default,
      paragraph = '<w:keepNext/><w:spacing w:before="240" w:after="120"/>',
      run = "<w:b/>", origin = "fallback")
  for (role in names(.journal_role_fallback)) {
    if (!is.null(resolved[[role]])) next
    if (role == "figure") {
      resolved[[role]] <- c(style = default,
        paragraph = '<w:keepNext/><w:ind w:left="0" w:firstLine="0"/><w:jc w:val="center"/>',
        run = "", origin = "fallback")
      next
    }
    source <- .journal_role_fallback[[role]]
    while (is.null(resolved[[source]])) source <- .journal_role_fallback[[source]]
    resolved[[role]] <- resolved[[source]]
    resolved[[role]][["origin"]] <- "fallback"
    # Only running text keeps the first-line indent of the body.
    if (source == "body" && role != "back_text") {
      xml <- gsub("<w:ind [^>]*/>", "", resolved[[role]][["paragraph"]])
      later <- regexpr("<w:(contextualSpacing|mirrorIndents|jc|textAlignment)\\b", xml)
      if (later < 0L) later <- nchar(xml) + 1L
      if (grepl("firstLine", resolved[[role]][["paragraph"]], fixed = TRUE))
        resolved[[role]][["paragraph"]] <- paste0(substr(xml, 1L, later - 1L),
          '<w:ind w:left="0" w:firstLine="0"/>', substring(xml, later))
    }
  }
  if (is.null(resolved$table_body)) {
    # Cells use the body font, two points smaller and without extra spacing.
    size <- suppressWarnings(as.numeric(sub(".*<w:sz w:val=\"([0-9]+)\".*", "\\1",
      resolved$body[["run"]])))
    if (!is.finite(size)) size <- suppressWarnings(as.numeric(
      .ms_style_value(styles, resolved$body[["style"]], "size")))
    if (!is.finite(size)) size <- 22
    size <- max(16, size - 4)
    font <- regmatches(resolved$body[["run"]],
                       regexpr("<w:rFonts [^>]*/>", resolved$body[["run"]]))
    resolved$table_body <- c(style = resolved$body[["style"]],
      paragraph = paste0('<w:spacing w:before="20" w:after="20" w:line="240" ',
        'w:lineRule="auto"/><w:ind w:left="0" w:right="0" w:firstLine="0"/>'),
      run = sprintf('%s<w:sz w:val="%d"/><w:szCs w:val="%d"/>',
        if (length(font)) font else "", as.integer(size), as.integer(size)),
      origin = "fallback")
  }
  # Journals such as MDPI write "Funding: text" in one back-matter style.
  inline <- sample$role == "back_text" & nzchar(sample$statement)
  if (sum(inline) >= 2L && !identical(resolved$back_heading[["origin"]], "style"))
    resolved$back_heading <- resolved$back_text
  sections <- xml2::xml_find_all(document, "//w:body//w:sectPr", .ns_ms)
  if (!length(sections)) abort_quipu("errors.manuscript_template_invalid")
  columns <- suppressWarnings(as.integer(xml2::xml_attr(
    xml2::xml_find_first(sections, "w:cols", .ns_ms), "num")))
  recognized <- unique(sample$role[!sample$role %in%
    c("empty", "keep", "body", "other", "exclude")])
  list(document = document, styles = styles, roles = resolved, default = default,
       section = sections[[length(sections)]],
       ruled_tables = .ms_ruled_tables(document, directory),
       bold_label = names(shown)[vapply(names(shown), function(role)
         role %in% c("figure_caption", "table_caption", "keywords") &&
           .ms_bold_label(nodes[shown[[role]]]), logical(1))],
       columns = max(1L, columns, na.rm = TRUE), recognized = recognized,
       statements = setdiff(unique(sample$statement[
         sample$role %in% c("back_heading", "back_text")]), c("", "container")))
}

#' Read how a journal template formats each part
#'
#' Matches manuscript roles to the paragraph styles of a journal's Word
#' template. When the template has no named style for a part, its example
#' paragraph is used instead; parts that the template does not show borrow
#' the format of a similar one.
#'
#' @param template Path to a journal template (`.docx`, `.dotx`, or a `.dot`
#'   file saved in the modern Word format).
#' @return A data frame with `role`, `style` (style name in the template) and
#'   `origin`: `"style"` for a named style, `"example"` for a formatted example
#'   and `"fallback"` for a borrowed format. Attribute `styles` lists every
#'   paragraph style in the template.
#' @export
#' @examples
#' template <- file.path(quipu_examples(), "invitation_letter.docx")
#' read_journal_template(template)
read_journal_template <- function(template) {
  directory <- .ms_unpack(template)
  on.exit(unlink(directory, recursive = TRUE), add = TRUE)
  information <- .ms_read_template(directory)
  roles <- information$roles
  ids <- vapply(roles, `[[`, character(1), "style")
  styles <- information$styles
  result <- data.frame(role = names(roles),
    style = unname(styles$name[match(ids, styles$id)]),
    origin = unname(vapply(roles, `[[`, character(1), "origin")),
    stringsAsFactors = FALSE)
  attr(result, "styles") <- sort(unique(styles$name[
    styles$type %in% "paragraph" & nzchar(styles$id)]))
  attr(result, "statements") <- information$statements
  attr(result, "columns") <- information$columns
  # A usable template shows a title, abstract, headings or references.
  attr(result, "is_article") <- length(intersect(information$recognized,
    c("abstract", "abstract_heading", "keywords", "reference_heading"))) >= 1L ||
    sum(result$origin == "style") >= 6L
  result
}
