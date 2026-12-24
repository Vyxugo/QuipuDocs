# Recognize the parts of a scientific manuscript written in Word.
# Authors rarely use styles consistently, so every part is inferred from
# several signals (style, appearance, wording, numbering and position) and
# carries a confidence that the user can review before formatting.

.ns_ms <- c(
  w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main",
  r = "http://schemas.openxmlformats.org/officeDocument/2006/relationships",
  wp = "http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing",
  a = "http://schemas.openxmlformats.org/drawingml/2006/main",
  m = "http://schemas.openxmlformats.org/officeDocument/2006/math"
)

# Every role that a manuscript block can take, in display order.
.manuscript_roles <- c(
  "title", "authors", "affiliation", "correspondence", "abstract_heading",
  "abstract", "keywords", "heading1", "heading2", "heading3", "body",
  "list_item", "equation", "figure", "figure_caption", "table_caption",
  "table", "table_note", "back_heading", "back_text", "reference_heading",
  "reference", "other", "exclude"
)

.manuscript_heading_words <- list(
  abstract = "abstract|summary|resumen|resumo",
  keywords = "key ?words?|palabras? clave|palavras[- ]chave|index terms",
  introduction = "introduction|introducci[o\u00f3]n|introdu[c\u00e7][a\u00e3]o|background|antecedentes",
  body = paste0(
    "(materials?|methods?|methodology|experimental)( and | & )?(materials?|methods?|methodology|procedures?|section)?|",
    "materiales? y m[e\u00e9]todos?|metodolog[i\u00ed]a|m[e\u00e9]todos|materia(l|is) e m[e\u00e9]todos|",
    "results?( and | & )discussions?|results?|resultados?( y | e )discusi?[o\u00f3a\u00e3]n?o?|resultados?|",
    "discussions?|discusi[o\u00f3]n|discuss[a\u00e3]o|conclusions?|conclusi[o\u00f3]n(es)?|conclus[a\u00f5o\u00e3]o?(es)?"),
  optional = paste0(
    "limitations?( and .{3,40})?|limitaciones( y .{3,40})?|theory|literature review|",
    "marco te[o\u00f3]rico|recommendations?|recomendaciones"),
  references = paste0(
    "references?|referencias?( bibliogr[a\u00e1]ficas)?|bibliography|bibliograf[i\u00ed]a|",
    "literature cited|literatura citada|works cited|refer[e\u00ea]ncias")
)

# Statements that journals usually request after the conclusions.
.manuscript_statements <- c(
  acknowledgments = "acknowledge?ments?|agradecimientos?|agradecimentos?",
  funding = "funding( (information|statement|sources?))?|financial (support|disclosure)|financiamiento|financiaci[o\u00f3]n|fuentes? de financiamiento",
  data = "data( and code)? availability( statement)?|availability of data.{0,30}|disponibilidad de (los )?datos",
  contributions = "authors?['\u2019]?s?['\u2019]? contributions?|credit author.{0,40}|contribuci[o\u00f3]n(es)? de (los )?autore?s?",
  conflict = "(declaration of )?(conflicts?|competing) (of )?interests?( statement)?|conflictos? de inter[e\u00e9]s(es)?",
  ethics = "ethic(s|al).{0,40}|institutional review board statement|informed consent.{0,20}|(consideraciones|aspectos|declaraci[o\u00f3]n) [e\u00e9]tic[ao]s?",
  supplementary = "supplement(ary|al) (materials?|information|data)|supporting information|material(es)? (complementario|suplementario)s?",
  abbreviations = "abbreviations?|abreviaturas?|nomenclature",
  orcid = "orcid( ids?)?",
  ai = "(use of |declaration of )?(generative )?(ai|artificial intelligence).{0,60}",
  container = "declarations?( (and|&) statements?)?|declaration statements?|declaraciones"
)

.ms_clean <- function(text) {
  text <- gsub("[[:space:]\u00a0]+", " ", text)
  trimws(text)
}

# Remove leading section numbers and trailing punctuation from a heading.
.ms_heading_core <- function(text) {
  text <- sub("^\\s*(\\d+(\\.\\d+)*|[IVX]+)[.)]?\\s+", "", .ms_clean(text))
  tolower(trimws(sub("[.:*]+\\s*$", "", text)))
}

.ms_matches <- function(text, pattern) {
  grepl(paste0("^(", pattern, ")$"), text, perl = TRUE)
}

.ms_statement_type <- function(text) {
  core <- .ms_heading_core(text)
  # Accept "Funding: text" as well as a separate heading.
  lead <- .ms_heading_core(sub("^([^:.]{3,60})[:.].*$", "\\1", .ms_clean(text)))
  for (name in names(.manuscript_statements)) {
    if (.ms_matches(core, .manuscript_statements[[name]])) return(name)
  }
  if (grepl("^[^:.]{3,60}[:.]\\s*\\S", .ms_clean(text))) {
    for (name in setdiff(names(.manuscript_statements), c("container", "ai"))) {
      if (.ms_matches(lead, .manuscript_statements[[name]])) return(name)
    }
  }
  ""
}

# Read paragraph and character styles with the properties used as signals.
.ms_styles <- function(directory) {
  path <- file.path(directory, "word", "styles.xml")
  empty <- data.frame(id = character(), name = character(), type = character(),
    based = character(), default = logical(), bold = character(),
    italic = character(), size = character(), align = character(),
    outline = character(), left = character(), right = character(),
    before = character(), after = character(),
    numbered = logical(), stringsAsFactors = FALSE)
  if (!file.exists(path)) return(empty)
  nodes <- xml2::xml_find_all(xml2::read_xml(path), "/w:styles/w:style", .ns_ms)
  if (!length(nodes)) return(empty)
  value <- function(xpath, attribute = "val") {
    xml2::xml_attr(xml2::xml_find_first(nodes, xpath, .ns_ms), attribute)
  }
  toggle <- function(tag) {
    found <- xml2::xml_find_first(nodes, paste0("w:rPr/w:", tag), .ns_ms)
    state <- xml2::xml_attr(found, "val")
    ifelse(is.na(xml2::xml_name(found)), NA_character_,
           ifelse(state %in% c("0", "false", "off"), "0", "1"))
  }
  id <- xml2::xml_attr(nodes, "styleId")
  name <- value("w:name")
  left <- value("w:pPr/w:ind", "left")
  right <- value("w:pPr/w:ind", "right")
  data.frame(
    id = ifelse(is.na(id), "", id), name = ifelse(is.na(name), id, name),
    type = xml2::xml_attr(nodes, "type"), based = value("w:basedOn"),
    default = xml2::xml_attr(nodes, "default") %in% c("1", "true"),
    bold = toggle("b"), italic = toggle("i"),
    size = value("w:rPr/w:sz"), align = value("w:pPr/w:jc"),
    outline = value("w:pPr/w:outlineLvl"),
    left = ifelse(is.na(left), value("w:pPr/w:ind", "start"), left),
    right = ifelse(is.na(right), value("w:pPr/w:ind", "end"), right),
    before = value("w:pPr/w:spacing", "before"),
    after = value("w:pPr/w:spacing", "after"),
    numbered = !is.na(value("w:pPr/w:numPr/w:numId")),
    stringsAsFactors = FALSE
  )
}

# Resolve one style property through the basedOn chain.
.ms_style_value <- function(styles, id, property) {
  seen <- character()
  while (!is.na(id) && nzchar(id) && !id %in% seen) {
    seen <- c(seen, id)
    row <- match(id, styles$id)
    if (is.na(row)) break
    value <- styles[[property]][[row]]
    if (!is.na(value)) return(value)
    id <- styles$based[[row]]
  }
  NA_character_
}

.ms_text_xpath <- paste0(
  ".//*[(self::w:t or self::m:t or self::w:tab or self::w:br) and ",
  "not(ancestor::w:del) and not(ancestor::w:txbxContent)]")

.ms_node_text <- function(node) {
  parts <- xml2::xml_find_all(node, .ms_text_xpath, .ns_ms)
  if (!length(parts)) return("")
  text <- xml2::xml_text(parts)
  text[xml2::xml_name(parts) %in% c("tab", "br")] <- " "
  paste(text, collapse = "")
}

# Body-level nodes, unwrapping content controls that hold whole paragraphs.
.ms_body_nodes <- function(document) {
  xml2::xml_find_all(document, paste0(
    "/w:document/w:body/*[not(self::w:sdt) and not(self::w:sectPr)] | ",
    "/w:document/w:body/w:sdt/w:sdtContent/*"), .ns_ms)
}

# One row of measurable features per block.
.ms_features <- function(document, styles) {
  nodes <- .ms_body_nodes(document)
  count <- length(nodes)
  if (!count) abort_quipu("errors.manuscript_empty")
  kind <- xml2::xml_name(nodes)
  default_style <- styles$id[styles$default & styles$type %in% "paragraph"]
  default_style <- if (length(default_style)) default_style[[1L]] else ""
  style <- xml2::xml_attr(
    xml2::xml_find_first(nodes, "w:pPr/w:pStyle", .ns_ms), "val")
  style[is.na(style) | !style %in% styles$id] <- default_style
  unique_styles <- unique(style)
  lookup <- function(property) {
    values <- vapply(unique_styles, function(id)
      .ms_style_value(styles, id, property), character(1))
    unname(values[match(style, unique_styles)])
  }
  style_name <- styles$name[match(style, styles$id)]
  style_name[is.na(style_name)] <- ""
  style_bold <- lookup("bold") %in% "1"
  style_italic <- lookup("italic") %in% "1"
  style_size <- suppressWarnings(as.numeric(lookup("size")) / 2)
  style_align <- lookup("align")
  outline <- suppressWarnings(as.integer(lookup("outline")))
  direct_outline <- suppressWarnings(as.integer(xml2::xml_attr(
    xml2::xml_find_first(nodes, "w:pPr/w:outlineLvl", .ns_ms), "val")))
  heading_name <- suppressWarnings(as.integer(sub(
    "^(heading|t[i\u00ed]tulo) ?([1-9])$", "\\2", tolower(style_name))))
  level <- ifelse(!is.na(heading_name), heading_name,
    ifelse(!is.na(direct_outline), direct_outline + 1L, outline + 1L))
  align <- xml2::xml_attr(
    xml2::xml_find_first(nodes, "w:pPr/w:jc", .ns_ms), "val")
  align <- ifelse(is.na(align), style_align, align)

  text <- character(count)
  bold <- italic <- logical(count)
  size <- rep(NA_real_, count)
  is_on <- function(runs, tag, inherited) {
    found <- xml2::xml_find_first(runs, paste0("w:rPr/w:", tag), .ns_ms)
    state <- xml2::xml_attr(found, "val")
    ifelse(is.na(xml2::xml_name(found)), inherited,
           !state %in% c("0", "false", "off"))
  }
  for (i in seq_len(count)) {
    if (kind[[i]] == "tbl") {
      text[[i]] <- .ms_clean(paste(vapply(
        xml2::xml_find_all(nodes[[i]], ".//w:p", .ns_ms),
        .ms_node_text, character(1)), collapse = " | "))
      next
    }
    if (kind[[i]] != "p") next
    text[[i]] <- .ms_clean(.ms_node_text(nodes[[i]]))
    if (!nzchar(text[[i]])) next
    runs <- xml2::xml_find_all(nodes[[i]], ".//w:r[w:t]", .ns_ms)
    run_text <- trimws(xml2::xml_text(runs))
    runs <- runs[nzchar(run_text)]
    if (!length(runs)) next
    bold[[i]] <- all(is_on(runs, "b", style_bold[[i]]))
    italic[[i]] <- all(is_on(runs, "i", style_italic[[i]]))
    run_size <- suppressWarnings(as.numeric(xml2::xml_attr(
      xml2::xml_find_first(runs, "w:rPr/w:sz", .ns_ms), "val")) / 2)
    run_size[is.na(run_size)] <- style_size[[i]]
    size[[i]] <- if (all(is.na(run_size))) NA else max(run_size, na.rm = TRUE)
  }
  first <- function(xpath) !is.na(xml2::xml_name(
    xml2::xml_find_first(nodes, xpath, .ns_ms)))
  # Google Docs exports equations as pictures described by "$latex$".
  description <- xml2::xml_attr(xml2::xml_find_first(
    nodes, ".//wp:docPr", .ns_ms), "descr")
  extent <- suppressWarnings(as.numeric(xml2::xml_attr(
    xml2::xml_find_first(nodes, ".//wp:extent", .ns_ms), "cy")))
  # Google Docs restarts page numbers at each document tab.
  restarts <- first(paste0("w:pPr/w:sectPr | self::w:p[not(w:pPr/w:sectPr)]/",
    "following::w:sectPr[1]")) & !is.na(suppressWarnings(as.integer(
    xml2::xml_attr(xml2::xml_find_first(nodes,
      "(w:pPr/w:sectPr | following::w:sectPr)[1]/w:pgNumType", .ns_ms),
      "start"))))
  section <- cumsum(c(0L, utils::head(as.integer(first("w:pPr/w:sectPr")), -1L)))
  data.frame(
    block = seq_len(count), kind = kind, text = text, style = style_name,
    level = level, bold = bold, italic = italic, size = size,
    centered = align %in% "center", section = section,
    restarts = restarts, drawing = first(".//w:drawing | .//w:pict | .//w:object"),
    formula_image = startsWith(ifelse(is.na(description), "", description), "$"),
    height = extent, math = first(".//m:oMath"),
    list = first("w:pPr/w:numPr"), stringsAsFactors = FALSE
  )
}

.ms_caption_pattern <- function(words) {
  paste0("^(", words, ")\\.?\\s*([A-Z]{0,2}\\d+[A-Za-z]?|[IVX]+)?\\s*[.:|\u2013-]\\s*\\S")
}
.ms_table_words <- "supplementary table|table|tabla|cuadro|tabela|quadro"
.ms_figure_words <- "supplementary figure|figure|figura|fig|scheme|esquema|gr[a\u00e1]fico|map|mapa|plate"

# Find where the article ends when the file also holds letters or replies.
.ms_article_end <- function(features, title, references) {
  count <- nrow(features)
  if (is.na(references) || references >= count) return(count)
  after <- seq.int(references + 1L, count)
  text <- features$text[after]
  repeated <- nchar(title) > 30L & tolower(text) == tolower(title)
  foreign <- grepl(paste0(
    "^(dear (editor|reviewer|dr|prof)|cover letter|carta de presentaci|",
    "estimad[oa]s? (editor|revisor)|respon(se|ses) to (the )?(reviewer|editor)|",
    "reviewer'?s? (comments?|#?\\d)|comentarios del? (los )?revisor)"),
    text, ignore.case = TRUE)
  sections <- features$section[after] > features$section[[references]] &
    features$restarts[after]
  hit <- which(repeated | foreign | sections)
  if (length(hit)) after[[hit[[1L]]]] - 1L else count
}

# Assign one role and one confidence (0 to 1) to every block.
.ms_classify <- function(features) {
  count <- nrow(features)
  role <- rep("", count)
  confidence <- rep(0, count)
  text <- features$text
  core <- vapply(text, .ms_heading_core, character(1), USE.NAMES = FALSE)
  length_text <- nchar(text)
  words <- lengths(strsplit(text, " ", fixed = TRUE))
  paragraph <- features$kind == "p"
  filled <- paragraph & nzchar(text)
  set <- function(index, value, score) {
    role[index] <<- value
    confidence[index] <<- score
  }
  dictionary <- .manuscript_heading_words
  short <- filled & length_text <= 140L & words <= 18L
  statement <- character(count)
  statement[filled] <- vapply(text[filled], .ms_statement_type, character(1))

  set(which(!filled & paragraph), "empty", 1)
  set(which(!paragraph & features$kind != "tbl"), "keep", 1)

  is_reference_heading <- short & .ms_matches(core, dictionary$references)
  reference_start <- which(is_reference_heading)
  # The first one followed by several long paragraphs is the actual list.
  if (length(reference_start) > 1L) {
    following <- vapply(reference_start, function(i) {
      nearby <- seq.int(i + 1L, min(count, i + 6L))
      if (i >= count) 0 else sum(length_text[nearby] > 60L)
    }, numeric(1))
    reference_start <- reference_start[which.max(following >= 3)]
  }
  references <- if (length(reference_start)) reference_start[[1L]] else NA_integer_

  abstract_label <- filled & .ms_matches(core, dictionary$abstract)
  abstract_inline <- filled & length_text > 80L & grepl(paste0(
    "^(", dictionary$abstract, ")\\s*[.:\u2013-]"), text, ignore.case = TRUE)
  keyword <- filled & grepl(paste0("^(", dictionary$keywords, ")\\b"), text,
                            ignore.case = TRUE)
  table_caption <- filled & grepl(.ms_caption_pattern(.ms_table_words), text,
                                  ignore.case = TRUE)
  figure_caption <- filled & grepl(.ms_caption_pattern(.ms_figure_words), text,
                                   ignore.case = TRUE)

  introduction <- which(short & .ms_matches(core, dictionary$introduction))
  anchors <- which(abstract_label | abstract_inline | keyword)
  main <- which(short & .ms_matches(core, dictionary$body))
  if (!is.na(references)) {
    introduction <- introduction[introduction < references]
    anchors <- anchors[anchors < references]
    main <- main[main < references]
  }
  body_start <- if (length(introduction)) introduction[[1L]]
    else if (length(anchors)) {
      last <- max(anchors[anchors <= anchors[[1L]] + 25L])
      later <- which(filled & seq_len(count) > last)
      # Skip the abstract text when only its label was found.
      if (!keyword[[last]] && !abstract_inline[[last]] && length(later) > 1L)
        later <- later[-1L]
      if (length(later)) later[[1L]] else count + 1L
    } else if (length(main)) main[[1L]] else NA_integer_
  front_end <- if (is.na(body_start)) 0L else body_start - 1L

  # Front matter ----------------------------------------------------------
  front <- which(filled & seq_len(count) <= front_end)
  header_end <- if (length(anchors) && front_end) min(anchors[[1L]], front_end + 1L)
    else front_end + 1L
  first_statement <- which(nzchar(statement) & seq_len(count) < header_end)
  if (length(first_statement)) header_end <- first_statement[[1L]]
  header <- front[front < header_end]
  institution <- paste0(
    "universi|facult|institut|depart|school|escuela|college|laborator|",
    "cent(ro|er|re)\\b|ministr|hospital|academ|compan|affiliation|afiliaci|",
    "programa|division|foundation|organi[sz]ation")
  title_index <- NA_integer_
  if (length(header)) {
    styled <- header[tolower(features$style[header]) %in%
      c("title", "t\u00edtulo", "titulo", "puesto")]
    candidate <- header[length_text[header] >= 4L &
      !grepl("^(type of (the )?paper|article|original (research )?article|review|art[i\u00ed]culo( original| cient[i\u00ed]fico)?|research article|manuscript|manuscrito)$",
             core[header]) & !grepl("@", text[header], fixed = TRUE)]
    title_index <- if (length(styled)) styled[[1L]]
      else if (length(candidate)) candidate[[1L]] else NA_integer_
  }
  if (!is.na(title_index)) {
    styled <- tolower(features$style[[title_index]]) %in%
      c("title", "t\u00edtulo", "titulo", "puesto")
    looks <- features$bold[[title_index]] || features$centered[[title_index]]
    set(title_index, "title", if (styled) 0.95 else if (looks &&
      words[[title_index]] >= 4L) 0.85 else 0.6)
  }
  authors_found <- FALSE
  for (i in setdiff(header, title_index)) {
    value <- text[[i]]
    capitals <- sum(grepl("^[[:upper:]]", strsplit(value, "[ ,;-]+")[[1L]]))
    ratio <- capitals / max(1L, length(strsplit(value, "[ ,;-]+")[[1L]]))
    if (grepl("correspond", value, ignore.case = TRUE) ||
        (grepl("^\\s*\\*", value) && grepl("@", value, fixed = TRUE))) {
      set(i, "correspondence", 0.95)
    } else if (grepl(institution, value, ignore.case = TRUE)) {
      set(i, "affiliation", 0.9)
    } else if (grepl("@", value, fixed = TRUE) ||
               grepl("\\d{4}-\\d{4}-\\d{4}-\\d{3}[\\dX]", value, perl = TRUE)) {
      set(i, "correspondence", 0.7)
    } else if (!authors_found && !is.na(title_index) && i > title_index &&
               ratio >= 0.55 && words[[i]] >= 2L) {
      set(i, "authors", if (grepl("[,;]| and | y |\\d|&", value)) 0.9 else 0.7)
      authors_found <- TRUE
    } else if (authors_found && ratio >= 0.7 && grepl("[,;]", value) &&
               role[[i - 1L]] %in% c("authors", "empty")) {
      set(i, "authors", 0.6)
    } else if (!authors_found && !is.na(title_index) && i > title_index &&
               words[[i]] >= 4L && ratio < 0.55) {
      set(i, "title", 0.5)
    } else set(i, "other", 0.3)
  }

  # Abstract, keywords and declarations placed before the introduction.
  # Statements are also recognized after the conclusions.
  state <- ""
  body_statements <- FALSE
  for (i in seq_len(count)) {
    if (!is.na(references) && i >= references) break
    if (role[[i]] == "empty" || !paragraph[[i]] || nzchar(role[[i]])) next
    in_front <- i <= front_end
    if (abstract_label[[i]] && in_front) {
      set(i, "abstract_heading", 0.95); state <- "abstract"; next
    }
    if (abstract_inline[[i]] && in_front) {
      set(i, "abstract", 0.9); state <- "abstract"; next
    }
    if (keyword[[i]] && in_front) {
      set(i, "keywords", 0.95); state <- if (words[[i]] <= 3L) "keywords" else ""
      next
    }
    if (nzchar(statement[[i]]) && (in_front || length_text[[i]] > 0L)) {
      heading_only <- .ms_matches(core[[i]], .manuscript_statements[[statement[[i]]]])
      # "Data availability" as a sentence inside the body is not a heading.
      if (heading_only && short[[i]]) {
        set(i, "back_heading", if (statement[[i]] == "ai") 0.6 else 0.9)
        state <- "back"
        next
      }
      if (!heading_only) {
        set(i, "back_text", 0.85); state <- "back"; next
      }
    }
    if (in_front && state == "abstract") { set(i, "abstract", 0.85); next }
    if (in_front && state == "keywords") { set(i, "keywords", 0.85); state <- ""; next }
    if (in_front) {
      set(i, if (state == "back") "back_text" else "other",
          if (state == "back") 0.85 else 0.3)
      next
    }
    known <- short[[i]] && (.ms_matches(core[[i]], dictionary$introduction) ||
                              .ms_matches(core[[i]], dictionary$body) ||
                              .ms_matches(core[[i]], dictionary$optional))
    if (state == "back" && !known && is.na(features$level[[i]]) &&
        !table_caption[[i]] && !figure_caption[[i]]) {
      set(i, "back_text", 0.8)
      next
    }
    state <- ""
  }

  # Body ------------------------------------------------------------------
  reference_limit <- if (is.na(references)) count + 1L else references
  ends_sentence <- grepl("[.;,]$", text)
  numbering <- regmatches(text, regexpr("^\\d+(\\.\\d+)*[.)]?(?=\\s+[[:alpha:]])",
                                        text, perl = TRUE))
  number_depth <- integer(count)
  has_number <- grepl("^\\d+(\\.\\d+)*[.)]?\\s+[[:alpha:]]", text)
  number_depth[has_number] <- lengths(strsplit(sub("[.)]$", "", numbering), ".",
                                               fixed = TRUE))
  for (i in which(paragraph)) {
    if (nzchar(role[[i]]) && role[[i]] != "empty") next
    drawing <- features$drawing[[i]]
    if (length_text[[i]] <= 12L && (drawing || features$math[[i]])) {
      small <- !is.na(features$height[[i]]) && features$height[[i]] < 7e5
      if (features$math[[i]] || features$formula_image[[i]]) {
        set(i, "equation", 0.95)
      } else if (drawing && small) set(i, "equation", 0.5)
      else set(i, "figure", 0.95)
      next
    }
    if (role[[i]] == "empty") next
    if (table_caption[[i]]) { set(i, "table_caption", 0.95); next }
    if (figure_caption[[i]]) { set(i, "figure_caption", 0.95); next }
    if (i >= reference_limit) next
    level <- features$level[[i]]
    known <- short[[i]] && (.ms_matches(core[[i]], dictionary$introduction) ||
                              .ms_matches(core[[i]], dictionary$body))
    if (known) {
      # The dictionary fixes the level even when the author styled it oddly.
      set(i, if (!is.na(level) && level > 1L && number_depth[[i]] > 1L)
        paste0("heading", min(3L, number_depth[[i]])) else "heading1", 0.95)
    } else if (short[[i]] && is.na(level) && number_depth[[i]] == 0L &&
               .ms_matches(core[[i]], dictionary$optional)) {
      set(i, "heading1", 0.75)
    } else if (!is.na(level) && length_text[[i]] <= 200L) {
      depth <- if (number_depth[[i]] > 0L) number_depth[[i]] else level
      set(i, paste0("heading", min(3L, max(1L, depth))), 0.9)
    } else if (short[[i]] && number_depth[[i]] > 0L && !features$list[[i]] &&
               !ends_sentence[[i]]) {
      set(i, paste0("heading", min(3L, number_depth[[i]])),
          if (features$bold[[i]] || features$italic[[i]]) 0.85 else 0.6)
    } else if (short[[i]] && !ends_sentence[[i]] && !features$list[[i]] &&
               (features$bold[[i]] || (features$italic[[i]] && words[[i]] <= 12L))) {
      set(i, if (features$bold[[i]]) "heading2" else "heading3", 0.6)
    } else if (features$list[[i]]) set(i, "list_item", 0.9)
    else if (length_text[[i]] >= 60L || ends_sentence[[i]]) set(i, "body", 0.9)
    else set(i, "body", 0.55)
  }
  set(which(features$kind == "tbl"), "table", 0.95)
  # A contact table in the front matter is metadata, not a results table.
  contact <- which(features$kind == "tbl" & seq_len(count) <= front_end &
                     grepl("orcid|e-?mail|correo", text, ignore.case = TRUE))
  # Journals ask for it in their submission form, so it is left out, unless it
  # holds the only e-mail address of the front matter.
  address <- "[[:alnum:]._-]+@[[:alnum:]-]+[.][[:alnum:].]+"
  elsewhere <- any(grepl(address, text[setdiff(front, contact)]))
  set(contact, if (elsewhere) "exclude" else "other", if (elsewhere) 0.6 else 0.5)

  # Notes directly below tables.
  previous <- ""
  for (i in seq_len(count)) {
    if (role[[i]] %in% c("empty", "keep")) next
    if (previous %in% c("table", "table_note") && filled[[i]] &&
        role[[i]] %in% c("body", "back_text", "") &&
        (grepl("^(notes?|notas?|source|fuente)\\s*[.:]", text[[i]],
               ignore.case = TRUE) ||
         (previous == "table" && grepl("^(\\*|[a-d\u00b9\u00b2\u00b3])\\s", text[[i]])))) {
      set(i, "table_note", 0.9)
    }
    previous <- role[[i]]
  }

  # References and trailing material.
  if (!is.na(references)) {
    set(references, "reference_heading", 0.95)
    tail_rows <- which(seq_len(count) > references & filled & !nzchar(role))
    in_list <- TRUE
    for (i in tail_rows) {
      heading_like <- short[[i]] && !ends_sentence[[i]] &&
        (grepl("^(appendix|ap[e\u00e9]ndice|anexos?|annex|supplementary|figure legends?|tables?|figures?|tablas|figuras)\\b",
               core[[i]]) || (!is.na(features$level[[i]]) && words[[i]] <= 12L))
      if (nzchar(statement[[i]]) && short[[i]]) {
        set(i, "back_heading", 0.8); in_list <- FALSE
      } else if (heading_like) {
        set(i, "heading1", 0.7); in_list <- FALSE
      } else if (in_list) {
        cited <- grepl("(19|20)\\d{2}|doi|https?://", text[[i]])
        set(i, "reference", if (cited) 0.95 else 0.55)
      } else set(i, if (nzchar(statement[[i]]) ||
        any(role[seq_len(i - 1L)] == "back_heading" &
              seq_len(i - 1L) > references)) "back_text" else "body", 0.6)
    }
  }
  title <- if (is.na(title_index)) "" else text[[title_index]]
  end <- .ms_article_end(features, title, references)
  extra <- which(seq_len(count) > end & !role %in% c("empty", "keep"))
  set(extra, "exclude", 0.7)
  role[!nzchar(role)] <- "body"
  # Working notes stay in the document, but the author has to look at them.
  notes <- which(filled & paragraph & !role %in% c("exclude", "reference") &
                   grepl(.ms_draft_pattern, text, ignore.case = TRUE, perl = TRUE))
  confidence[notes] <- pmin(confidence[notes], 0.5)
  features$role <- role
  features$confidence <- confidence
  features$statement <- statement
  attr(features, "article_end") <- end
  features
}

# Notes authors leave for themselves or their coauthors while writing.
.ms_draft_pattern <- paste0(
  "^\\W*(to-?do|pendiente|borrador|draft|falta|ojo|fixme|nota para|note to|",
  "comentario|comment|revisar|check this)\\b\\s*[:\u2013-]|",
  "\\[\\s*(insert|insertar|add|agregar|completar|complete|pendiente|citation needed|cita|xx+)\\b[^]]*\\]|",
  "\\bx{3,}\\b|\\?{3,}|lorem ipsum")

.ms_status <- function(role, confidence) {
  ifelse(role == "other" & confidence < 0.5, "unrecognized",
         ifelse(confidence >= 0.8, "sure", "review"))
}

.ms_unpack <- function(file) {
  directory <- tempfile("quipu_manuscript_")
  dir.create(directory)
  .unpack_docx(file, directory)
  directory
}

#' Recognize the parts of a manuscript
#'
#' Reads a Word manuscript and assigns a role (title, authors, headings,
#' captions, references and so on) to every paragraph and table. Recognition
#' combines styles, appearance, wording, numbering and position, so it does not
#' require the author to use Word styles. The original file is never modified.
#'
#' @param file Path to a `.docx` manuscript.
#' @return A data frame with one row per non-empty block: `block` (position in
#'   the document), `role`, `status` (`"sure"`, `"review"` or
#'   `"unrecognized"`), `confidence`, and `text`. Edit `role` to correct the
#'   recognition before calling `format_manuscript()`. Text after the article,
#'   such as cover letters or replies to reviewers, gets the role `"exclude"`.
#' @export
#' @examples
#' letter <- file.path(quipu_examples(), "invitation_letter.docx")
#' head(read_manuscript(letter))
read_manuscript <- function(file) {
  directory <- .ms_unpack(file)
  on.exit(unlink(directory, recursive = TRUE), add = TRUE)
  document <- xml2::read_xml(file.path(directory, "word", "document.xml"))
  features <- .ms_classify(.ms_features(document, .ms_styles(directory)))
  if (!any(nzchar(features$text))) abort_quipu("errors.manuscript_empty")
  shown <- !features$role %in% c("empty", "keep")
  result <- data.frame(
    block = features$block, role = features$role,
    status = .ms_status(features$role, features$confidence),
    confidence = features$confidence, text = features$text,
    stringsAsFactors = FALSE)[shown, , drop = FALSE]
  rownames(result) <- NULL
  # Text left out after the article is one decision, not one per paragraph.
  left_out <- which(result$role == "exclude" & result$status == "review")
  repeated <- left_out[(left_out - 1L) %in% which(result$role == "exclude")]
  result$status[repeated] <- "sure"
  attr(result, "statements") <- unique(features$statement[
    shown & features$role %in% c("back_heading", "back_text") &
      nzchar(features$statement)])
  attr(result, "tracked_changes") <- length(xml2::xml_find_all(
    document, "//w:ins | //w:del", .ns_ms)) > 0L
  attr(result, "comments") <- length(xml2::xml_find_all(
    document, "//w:commentReference", .ns_ms)) > 0L
  result
}
