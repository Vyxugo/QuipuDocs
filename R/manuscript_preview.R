# Page-by-page view of a Word document, built without Word or Python so that
# it also works in the online app. R turns the document into HTML and a small
# script inside the page (inst/app/www/quipu-pages.js) splits it into sheets.

# Declarations of one w:pPr / w:rPr pair, as a named character vector.
.ms_css <- function(paragraph, run, theme) {
  css <- character()
  read <- function(node, path, attribute = "val")
    xml2::xml_attr(xml2::xml_find_first(node, path, .ns_ms), attribute)
  points <- function(value, divisor = 20) {
    value <- suppressWarnings(as.numeric(value))
    if (length(value) && is.finite(value)) paste0(round(value / divisor, 2), "pt")
  }
  put <- function(name, value)
    if (length(value) && !is.na(value)) css[[name]] <<- value
  if (!is.null(paragraph)) {
    align <- c(center = "center", right = "right", end = "right", left = "left",
               start = "left", both = "justify", distribute = "justify")
    put("text-align", unname(align[read(paragraph, "w:jc")]))
    for (side in c("before", "after")) {
      # Text pasted from the web uses an automatic distance of 14 points.
      automatic <- read(paragraph, "w:spacing", paste0(side, "Autospacing")) %in% c("1", "true")
      put(if (side == "before") "margin-top" else "margin-bottom",
          if (automatic) "14pt" else points(read(paragraph, "w:spacing", side)))
    }
    line <- suppressWarnings(as.numeric(read(paragraph, "w:spacing", "line")))
    if (is.finite(line)) put("line-height",
      if (read(paragraph, "w:spacing", "lineRule") %in% "exact") points(line)
      else if (read(paragraph, "w:spacing", "lineRule") %in% "atLeast")
        sprintf("max(%s, 1.17em)", points(line))
      else "calc(var(--lines)*var(--font))")
    if (is.finite(line) && !read(paragraph, "w:spacing", "lineRule") %in% c("exact", "atLeast"))
      put("--lines", as.character(round(line / 240, 3)))
    side <- function(first, second) {
      value <- read(paragraph, "w:ind", first)
      points(if (is.na(value)) read(paragraph, "w:ind", second) else value)
    }
    put("margin-left", side("left", "start"))
    put("margin-right", side("right", "end"))
    hanging <- points(read(paragraph, "w:ind", "hanging"))
    put("text-indent", if (is.null(hanging))
      points(read(paragraph, "w:ind", "firstLine")) else paste0("-", hanging))
    for (edge in c("top", "bottom", "left", "right")) {
      border <- .ms_node_or_null(paragraph, paste0("w:pBdr/w:", edge))
      if (!is.null(border)) {
        put(paste0("border-", edge), .ms_border_css(border))
        put(paste0("padding-", edge), points(xml2::xml_attr(border, "space"), 1))
      }
    }
    put("background", .ms_fill(read(paragraph, "w:shd", "fill")))
  }
  if (!is.null(run)) {
    font <- read(run, "w:rFonts", "ascii")
    themed <- read(run, "w:rFonts", "asciiTheme")
    if (!is.na(themed)) font <- theme[[if (grepl("^major", themed)) "major" else "minor"]]
    if (!is.na(font)) {
      put("font-family", .ms_font_css(font))
      put("--font", .ms_font_height(font))
    }
    put("font-size", points(read(run, "w:sz"), 2))
    color <- read(run, "w:color")
    if (grepl("^[0-9A-Fa-f]{6}$", color)) put("color", paste0("#", color))
    put("background", .ms_fill(read(run, "w:shd", "fill")))
    toggle <- function(tag, name, on, off) {
      node <- xml2::xml_find_first(run, paste0("w:", tag), .ns_ms)
      if (!is.na(xml2::xml_name(node))) put(name,
        if (xml2::xml_attr(node, "val") %in% c("0", "false", "off", "none")) off else on)
    }
    toggle("b", "font-weight", "bold", "normal")
    toggle("i", "font-style", "italic", "normal")
    toggle("u", "text-decoration", "underline", "none")
    toggle("strike", "text-decoration", "line-through", "none")
    toggle("caps", "text-transform", "uppercase", "none")
    toggle("smallCaps", "font-variant", "small-caps", "normal")
    toggle("vanish", "display", "none", "inline")
  }
  css
}

.ms_font_css <- function(font) {
  font <- gsub("[^[:alnum:] -]", "", font)
  sans <- grepl("arial|calibri|helvet|verdana|tahoma|segoe|aptos|sans|open|roboto",
                font, ignore.case = TRUE)
  similar <- if (grepl("calibri", font, ignore.case = TRUE)) "Carlito," else
    if (grepl("palatino", font, ignore.case = TRUE)) "Palatino,'Book Antiqua','TeX Gyre Pagella'," else ""
  paste0("'", font, "',", similar, if (sans) "Arial,sans-serif" else "'Times New Roman',serif")
}
# Natural line height of common fonts, relative to their size.
.ms_font_height <- function(font) {
  heights <- c(calibri = 1.22, segoe = 1.33, palatino = 1.35, cambria = 1.17,
    aptos = 1.28, "open sans" = 1.36, roboto = 1.17, verdana = 1.22, tahoma = 1.21,
    "century gothic" = 1.23, georgia = 1.14, garamond = 1.13, lato = 1.2,
    montserrat = 1.22, candara = 1.22, corbel = 1.22)
  found <- heights[vapply(names(heights), grepl, logical(1), x = tolower(font), fixed = TRUE)]
  as.character(if (length(found)) found[[1L]] else 1.15)
}
.ms_fill <- function(value)
  if (length(value) && grepl("^[0-9A-Fa-f]{6}$", value)) paste0("#", value) else NULL
.ms_border_css <- function(node) {
  kind <- xml2::xml_attr(node, "val")
  if (is.na(kind) || kind %in% c("nil", "none")) return("none")
  size <- suppressWarnings(as.numeric(xml2::xml_attr(node, "sz")))
  if (!is.finite(size)) size <- 4
  color <- .ms_fill(xml2::xml_attr(node, "color"))
  sprintf("%.2fpt %s %s", max(0.5, size / 8),
    if (kind == "double") "double" else if (grepl("dash", kind)) "dashed" else
      if (grepl("dot", kind)) "dotted" else "solid",
    if (is.null(color)) "#000" else color)
}

.ms_css_merge <- function(base, extra) {
  base[names(extra)] <- extra
  base
}
.ms_css_text <- function(css)
  if (length(css)) paste0(names(css), ":", css, collapse = ";") else ""

.ms_node_or_null <- function(node, path) {
  found <- xml2::xml_find_first(node, path, .ns_ms)
  if (is.na(xml2::xml_name(found))) NULL else found
}

.ms_theme_fonts <- function(directory) {
  fonts <- c(major = "Calibri", minor = "Calibri")
  path <- file.path(directory, "word", "theme", "theme1.xml")
  if (!file.exists(path)) return(fonts)
  theme <- xml2::read_xml(path)
  for (kind in names(fonts)) {
    font <- xml2::xml_attr(xml2::xml_find_first(theme, sprintf(
      "//*[local-name()='%sFont']/*[local-name()='latin']", kind)), "typeface")
    if (!is.na(font) && nzchar(font)) fonts[[kind]] <- font
  }
  fonts
}

# Small data URI, or NULL when the picture format cannot be shown.
.ms_picture_uri <- function(path) {
  type <- tolower(tools::file_ext(path))
  if (type == "svg") return(paste0("data:image/svg+xml;base64,",
    jsonlite::base64_enc(readBin(path, "raw", file.info(path)$size))))
  small <- tryCatch({
    image <- magick::image_read(path)[1L]
    information <- magick::image_info(image)
    if (information$width > 1400) image <- magick::image_scale(image, "1400")
    # Logos keep their transparency; photographs travel as JPEG.
    keep <- information$width * information$height < 4e5 || type == "gif"
    if (!keep) image <- magick::image_background(image, "white", flatten = TRUE)
    list(type = if (keep) "png" else "jpeg", data = if (keep)
      magick::image_write(image, format = "png") else
      magick::image_write(image, format = "jpeg", quality = 85))
  }, error = function(error) NULL)
  if (is.null(small)) return(NULL)
  paste0("data:image/", small$type, ";base64,", jsonlite::base64_enc(small$data))
}

# Automatic numbers of headings and lists.
.ms_numbering <- function(directory) {
  path <- file.path(directory, "word", "numbering.xml")
  if (!file.exists(path)) return(function(...) NULL)
  xml <- xml2::read_xml(path)
  numbers <- xml2::xml_find_all(xml, "w:num", .ns_ms)
  number_ids <- xml2::xml_attr(numbers, "numId")
  abstract_of <- xml2::xml_attr(xml2::xml_find_first(numbers, "w:abstractNumId", .ns_ms), "val")
  abstracts <- xml2::xml_find_all(xml, "w:abstractNum", .ns_ms)
  abstract_ids <- xml2::xml_attr(abstracts, "abstractNumId")
  counters <- new.env(parent = emptyenv())
  definitions <- new.env(parent = emptyenv())
  definition <- function(abstract) {
    if (is.null(definitions[[abstract]])) {
      levels <- xml2::xml_find_all(abstracts[[match(abstract, abstract_ids)]], "w:lvl", .ns_ms)
      read <- function(tag) xml2::xml_attr(
        xml2::xml_find_first(levels, paste0("w:", tag), .ns_ms), "val")
      start <- suppressWarnings(as.integer(read("start")))
      definitions[[abstract]] <- list(nodes = levels, format = read("numFmt"),
        text = read("lvlText"), start = ifelse(is.na(start), 1L, start),
        style = read("pStyle"), suffix = read("suff"))
    }
    definitions[[abstract]]
  }
  shape <- function(value, format) switch(format, lowerLetter = letters[(value - 1L) %% 26L + 1L],
    upperLetter = LETTERS[(value - 1L) %% 26L + 1L],
    lowerRoman = tolower(as.character(utils::as.roman(value))),
    upperRoman = as.character(utils::as.roman(value)), as.character(value))
  function(id, level = NA_integer_, style = NA_character_) {
    abstract <- abstract_of[match(id, number_ids)]
    if (is.na(abstract) || !abstract %in% abstract_ids) return(NULL)
    info <- definition(abstract)
    if (is.na(level)) level <- match(style, info$style) - 1L
    if (is.na(level)) level <- 0L
    at <- level + 1L
    if (at > length(info$format)) return(NULL)
    state <- counters[[abstract]]
    if (is.null(state)) state <- rep(NA_integer_, 9L)
    state[[at]] <- if (is.na(state[[at]])) info$start[[at]] else state[[at]] + 1L
    if (at < 9L) state[(at + 1L):9L] <- NA_integer_
    counters[[abstract]] <- state
    label <- info$text[[at]]
    if (info$format[[at]] %in% c("none", NA) || is.na(label)) label <- ""
    if (info$format[[at]] %in% "bullet") label <- "\u2022" else for (i in seq_len(at)) {
      value <- if (is.na(state[[i]])) info$start[[i]] else state[[i]]
      label <- gsub(paste0("%", i), shape(value, info$format[[i]]), label, fixed = TRUE)
    }
    list(label = label, node = info$nodes[[at]], suffix = info$suffix[[at]])
  }
}

# Build the page. `labels` holds the visible notes and the button text.
.ms_preview_html <- function(docx, output, labels = c(
    picture = "Picture: open the Word file to see it.",
    note = "Close to the final result. The Word file is the reference.",
    print = "Save as PDF")) {
  directory <- .ms_unpack(docx)
  on.exit(unlink(directory, recursive = TRUE), add = TRUE)
  document <- xml2::read_xml(file.path(directory, "word", "document.xml"))
  theme <- .ms_theme_fonts(directory)
  style_path <- file.path(directory, "word", "styles.xml")
  style_xml <- if (file.exists(style_path)) xml2::read_xml(style_path) else
    xml2::read_xml(sprintf('<w:styles xmlns:w="%s"/>', .ns_ms[["w"]]))
  next_number <- .ms_numbering(directory)
  defaults <- .ms_css(
    .ms_node_or_null(style_xml, "w:docDefaults/w:pPrDefault/w:pPr"),
    .ms_node_or_null(style_xml, "w:docDefaults/w:rPrDefault/w:rPr"), theme)
  defaults <- .ms_css_merge(c("font-family" = "'Times New Roman',serif",
    "font-size" = "10pt", "margin-top" = "0", "margin-bottom" = "0",
    "--lines" = "1", "--font" = "1.15",
    "line-height" = "calc(var(--lines)*var(--font))"), defaults)
  styles <- xml2::xml_find_all(style_xml, "w:style", .ns_ms)
  ids <- xml2::xml_attr(styles, "styleId")
  based <- xml2::xml_attr(xml2::xml_find_first(styles, "w:basedOn", .ns_ms), "val")
  kinds <- xml2::xml_attr(styles, "type")
  is_default <- xml2::xml_attr(styles, "default") %in% c("1", "true")
  normal <- ids[is_default & kinds %in% "paragraph"]
  normal <- if (length(normal)) normal[[1L]] else ""
  chain <- function(id) {
    found <- integer()
    while (!is.na(id) && nzchar(id)) {
      row <- match(id, ids)
      if (is.na(row) || row %in% found) break
      found <- c(found, row)
      id <- based[[row]]
    }
    found
  }
  # First value along the basedOn chain, closest style first.
  inherited <- function(id, path) {
    for (row in chain(id)) {
      node <- .ms_node_or_null(styles[[row]], path)
      if (!is.null(node)) return(node)
    }
    NULL
  }
  # Distance along the chain to the style that sets a property.
  distance <- function(id, path) {
    found <- which(vapply(chain(id), function(row)
      !is.null(.ms_node_or_null(styles[[row]], path)), logical(1)))
    if (length(found)) found[[1L]] else Inf
  }
  cache <- new.env(parent = emptyenv())
  rules <- character()
  style_class <- function(id, base = defaults, tag = "s") {
    key <- paste0(tag, id)
    if (is.null(cache[[key]])) {
      css <- base
      for (row in rev(chain(id))) css <- .ms_css_merge(css, .ms_css(
        .ms_node_or_null(styles[[row]], "w:pPr"),
        .ms_node_or_null(styles[[row]], "w:rPr"), theme))
      cache[[key]] <- paste0(tag, length(rules) + 1L)
      rules <<- c(rules, sprintf(".%s{%s}", cache[[key]], .ms_css_text(css)))
    }
    cache[[key]]
  }

  # Relationships differ between the document and each header or footer.
  targets <- character()
  use_part <- function(part) {
    path <- file.path(directory, "word", "_rels", paste0(part, ".rels"))
    targets <<- character()
    if (!file.exists(path)) return(invisible())
    relations <- xml2::xml_children(xml2::read_xml(path))
    targets <<- stats::setNames(xml2::xml_attr(relations, "Target"),
                                xml2::xml_attr(relations, "Id"))
  }
  pictures <- new.env(parent = emptyenv())
  picture_uri <- function(target) {
    path <- if (startsWith(target, "/")) file.path(directory, target)
      else file.path(directory, "word", target)
    if (!file.exists(path) || dir.exists(path)) return(NULL)
    if (is.null(pictures[[target]])) {
      uri <- .ms_picture_uri(path)
      pictures[[target]] <- if (is.null(uri)) "" else uri
    }
    if (nzchar(pictures[[target]])) pictures[[target]] else NULL
  }

  page <- NULL  # Geometry of the section being written, in twips.
  emu <- function(node, path, attribute = NULL) {
    found <- xml2::xml_find_first(node, path)
    value <- suppressWarnings(as.numeric(if (is.null(attribute))
      xml2::xml_text(found) else xml2::xml_attr(found, attribute)))
    if (is.finite(value)) value / 12700 else NA_real_
  }
  one_picture <- function(node, width, height) {
    blip <- xml2::xml_find_first(node, ".//*[local-name()='blip']")
    id <- xml2::xml_attr(blip, "embed")
    if (is.na(id)) id <- xml2::xml_attr(xml2::xml_find_first(node,
      ".//*[local-name()='imagedata']"), "id")
    target <- if (is.na(id)) NA_character_ else unname(targets[id])
    uri <- if (!is.na(target)) picture_uri(target)
    size <- if (is.finite(width)) sprintf("width:%.1fpt;%s", width,
      if (is.finite(height)) sprintf("aspect-ratio:%.4f;", width / height) else "") else ""
    if (is.null(uri)) return(sprintf('<span class="missing" style="%s">%s</span>',
      size, .ms_escape(labels[["picture"]])))
    crop <- xml2::xml_find_first(node, ".//*[local-name()='srcRect']")
    cut <- vapply(c("l", "t", "r", "b"), function(side) {
      value <- suppressWarnings(as.numeric(xml2::xml_attr(crop, side)))
      if (is.finite(value)) value / 1e5 else 0
    }, numeric(1))
    if (any(cut > 0) && is.finite(width) && is.finite(height)) {
      wide <- 1 - cut[["l"]] - cut[["r"]]
      tall <- 1 - cut[["t"]] - cut[["b"]]
      if (wide > 0 && tall > 0) return(sprintf(paste0(
        '<span class="crop" style="%s"><img alt="" src="%s" style="width:%.2f%%;',
        'height:%.2f%%;left:%.2f%%;top:%.2f%%"></span>'), size, uri,
        100 / wide, 100 / tall, -100 * cut[["l"]] / wide, -100 * cut[["t"]] / tall))
    }
    sprintf('<img alt="" src="%s" style="%s">', uri, size)
  }
  drawing <- function(node) {
    if (xml2::xml_name(node) == "AlternateContent") {
      choice <- xml2::xml_find_first(node,
        "*[local-name()='Choice']//*[local-name()='drawing']")
      if (is.na(xml2::xml_name(choice))) choice <- xml2::xml_find_first(node,
        "*[local-name()='Fallback']//*[local-name()='pict']")
      if (is.na(xml2::xml_name(choice))) return("")
      node <- choice
    }
    frame <- xml2::xml_find_first(node, "*[local-name()='inline' or local-name()='anchor']")
    if (is.na(xml2::xml_name(frame))) {
      # Older VML pictures and embedded objects keep their size as text.
      shape <- xml2::xml_attr(xml2::xml_find_first(node, ".//*[local-name()='shape']"), "style")
      measure <- function(name) suppressWarnings(as.numeric(sub(paste0(
        ".*(^|;)\\s*", name, ":([0-9.]+)pt.*"), "\\2", shape)))
      text <- xml2::xml_find_first(node, ".//w:txbxContent", .ns_ms)
      if (!is.na(xml2::xml_name(text)))
        return(sprintf('<div class="box">%s</div>', blocks(xml2::xml_children(text))))
      if (is.na(xml2::xml_name(xml2::xml_find_first(node, ".//*[local-name()='imagedata']"))))
        return("")
      return(one_picture(node, measure("width"), measure("height")))
    }
    width <- emu(frame, "*[local-name()='extent']", "cx")
    height <- emu(frame, "*[local-name()='extent']", "cy")
    text <- xml2::xml_find_first(frame, ".//w:txbxContent", .ns_ms)
    content <- if (!is.na(xml2::xml_name(text)))
      sprintf('<div class="box" style="width:%.1fpt">%s</div>', width,
              blocks(xml2::xml_children(text)))
    else if (length(xml2::xml_find_all(frame,
        ".//*[local-name()='blip' or local-name()='chart' or local-name()='relIds']")))
      one_picture(frame, width, height)
    else {
      # A simple shape: draw its fill or its line.
      fill <- xml2::xml_attr(xml2::xml_find_first(frame,
        ".//*[local-name()='spPr']/*[local-name()='solidFill']/*[local-name()='srgbClr']"), "val")
      line <- xml2::xml_attr(xml2::xml_find_first(frame,
        ".//*[local-name()='ln']/*[local-name()='solidFill']/*[local-name()='srgbClr']"), "val")
      has_line <- length(xml2::xml_find_all(frame,
        ".//*[local-name()='ln']/*[local-name()='solidFill']")) > 0L ||
        (!length(xml2::xml_find_all(frame, ".//*[local-name()='ln']/*[local-name()='noFill']")) &&
           length(xml2::xml_find_all(frame, ".//*[local-name()='lnRef'][@idx > 0]")) > 0L)
      sprintf('<span class="shape" style="width:%.1fpt;height:%.1fpt;%s%s"></span>',
        width, height, if (!is.na(fill)) paste0("background:#", fill, ";") else "",
        if (has_line) paste0(if (isTRUE(height < 2)) "border-top" else "border",
          ":1pt solid ", if (is.na(line)) "#444" else paste0("#", line)) else "")
    }
    if (xml2::xml_name(frame) == "inline") return(content)
    wrap <- xml2::xml_name(xml2::xml_find_first(frame, "*[starts-with(local-name(), 'wrap')]"))
    horizontal <- xml2::xml_find_first(frame, "*[local-name()='positionH']")
    vertical <- xml2::xml_find_first(frame, "*[local-name()='positionV']")
    align <- xml2::xml_text(xml2::xml_find_first(horizontal, "*[local-name()='align']"))
    from_x <- xml2::xml_attr(horizontal, "relativeFrom")
    from_y <- xml2::xml_attr(vertical, "relativeFrom")
    x <- emu(horizontal, "*[local-name()='posOffset']")
    y <- emu(vertical, "*[local-name()='posOffset']")
    y_align <- xml2::xml_text(xml2::xml_find_first(vertical, "*[local-name()='align']"))
    column <- (page$width - page$left - page$right) / 20
    # Horizontal position measured from the left edge of the text column.
    origin <- if (from_x %in% c("page", "leftMargin")) -page$left / 20 else
      if (from_x %in% "rightMargin") column else 0
    span <- if (from_x %in% "page") page$width / 20 else column
    if (is.na(x)) x <- switch(if (is.na(align)) "left" else align,
      center = (span - width) / 2, right = , outside = span - width, 0)
    left <- origin + x
    if (wrap %in% "wrapTopAndBottom")
      return(sprintf('<span class="block" style="margin-left:%.1fpt">%s</span>', left, content))
    if (wrap %in% c("wrapSquare", "wrapTight", "wrapThrough") &&
        !from_y %in% c("page", "margin", "topMargin")) {
      side <- if (left + width / 2 > column / 2) "right" else "left"
      return(sprintf('<span class="float" style="float:%s;margin:0 6pt">%s</span>',
                     side, content))
    }
    layer <- if (xml2::xml_attr(frame, "behindDoc") %in% c("1", "true")) 0L else 2L
    if (from_y %in% c("page", "margin", "topMargin", "bottomMargin")) {
      area <- if (from_y == "margin") (page$height - page$top - page$bottom) / 20
        else page$height / 20
      if (is.na(y)) y <- switch(if (is.na(y_align)) "top" else y_align,
        center = (area - height) / 2, bottom = area - height, 0)
      if (from_y == "margin") y <- y + page$top / 20
      if (from_y == "bottomMargin") y <- y + (page$height - page$bottom) / 20
      return(sprintf('<span class="pin" style="left:%.1fpt;top:%.1fpt;z-index:%d">%s</span>',
                     left + page$left / 20, y, layer, content))
    }
    sprintf('<span class="near" style="left:%.1fpt;top:%.1fpt;z-index:%d">%s</span>',
            left, if (is.na(y)) 0 else y, layer, content)
  }

  field <- list(depth = 0L, code = "", result = FALSE, done = FALSE)
  page_field <- function(code) {
    code <- toupper(trimws(code))
    if (grepl("^PAGE\\b", code)) '<span class="pg"></span>' else
      if (grepl("^(NUMPAGES|SECTIONPAGES)\\b", code)) '<span class="pn"></span>'
  }
  run_html <- function(piece, base) {
    simple <- xml2::xml_attr(xml2::xml_find_first(piece, "ancestor::w:fldSimple[1]", .ns_ms), "instr")
    content <- vapply(xml2::xml_children(piece), function(child) {
      name <- xml2::xml_name(child)
      if (name == "fldChar") {
        kind <- xml2::xml_attr(child, "fldCharType")
        if (kind %in% "begin") field <<- list(depth = field$depth + 1L, code = "",
                                              result = FALSE, done = FALSE)
        if (kind %in% "separate") field$result <<- TRUE
        if (kind %in% "end") {
          shown <- if (!field$done) page_field(field$code)
          field <<- list(depth = max(0L, field$depth - 1L), code = "",
                         result = FALSE, done = FALSE)
          if (!is.null(shown)) return(shown)
        }
        return("")
      }
      if (name == "instrText") {
        field$code <<- paste0(field$code, xml2::xml_text(child))
        return("")
      }
      if (name == "t") {
        code <- if (field$depth > 0L) field$code else if (!is.na(simple)) simple else ""
        special <- page_field(code)
        if (!is.null(special)) {
          if (field$done) return("")
          field$done <<- field$depth > 0L
          return(special)
        }
        return(.ms_escape(xml2::xml_text(child)))
      }
      switch(name, tab = , ptab = '<span class="tab"></span>',
        br = if (xml2::xml_attr(child, "type") %in% "page") '<span class="brk"></span>' else "<br>",
        cr = "<br>", noBreakHyphen = "&#8209;",
        sym = "&bull;", footnoteReference = , endnoteReference =
          sprintf("<sup>%s</sup>", .ms_escape(xml2::xml_attr(child, "id"))),
        drawing = , pict = , object = , AlternateContent = drawing(child), "")
    }, character(1))
    content <- paste(content, collapse = "")
    if (!nzchar(content)) return("")
    properties <- .ms_node_or_null(piece, "w:rPr")
    if (is.null(properties)) return(content)
    character_style <- xml2::xml_attr(
      xml2::xml_find_first(properties, "w:rStyle", .ns_ms), "val")
    css <- .ms_css(NULL, properties, theme)
    inner <- content
    vertical <- xml2::xml_attr(xml2::xml_find_first(properties, "w:vertAlign", .ns_ms), "val")
    if (vertical %in% "superscript") inner <- paste0("<sup>", inner, "</sup>")
    if (vertical %in% "subscript") inner <- paste0("<sub>", inner, "</sub>")
    class <- if (!is.na(character_style) && character_style %in% ids)
      sprintf(' class="%s"', style_class(character_style, character(), "c")) else ""
    if (!length(css) && !nzchar(class)) return(inner)
    sprintf('<span%s style="%s">%s</span>', class, .ms_escape(.ms_css_text(css)), inner)
  }
  inline <- function(node) {
    pieces <- xml2::xml_find_all(node, paste0(
      ".//w:r[not(ancestor::w:del) and not(ancestor::m:oMath)] | .//m:oMath"), .ns_ms)
    if (!length(pieces)) return("")
    # Runs inside a text box belong to that box, not to this paragraph.
    depth <- xml2::xml_find_num(node, "count(ancestor::w:txbxContent)", .ns_ms)
    own <- vapply(seq_along(pieces), function(i) xml2::xml_find_num(pieces[[i]],
      "count(ancestor::w:txbxContent)", .ns_ms) == depth, logical(1))
    paste(vapply(which(own), function(i) {
      piece <- pieces[[i]]
      if (xml2::xml_name(piece) == "oMath")
        paste0("<i>", .ms_escape(.ms_node_text(piece)), "</i>") else run_html(piece)
    }, character(1)), collapse = "")
  }
  paragraph <- function(node, cell_css = NULL) {
    properties <- .ms_node_or_null(node, "w:pPr")
    id <- xml2::xml_attr(xml2::xml_find_first(node, "w:pPr/w:pStyle", .ns_ms), "val")
    if (is.na(id) || !id %in% ids) id <- normal
    css <- .ms_css(properties, NULL, theme)
    content <- inline(node)
    flag <- function(path) {
      found <- .ms_node_or_null(node, paste0("w:pPr/", path))
      if (is.null(found)) found <- inherited(id, paste0("w:pPr/", path))
      !is.null(found) && !xml2::xml_attr(found, "val") %in% c("0", "false")
    }
    if (nzchar(content)) {
      number <- .ms_node_or_null(node, "w:pPr/w:numPr")
      direct <- !is.null(number)
      if (!direct) number <- inherited(id, "w:pPr/w:numPr")
      if (!is.null(number)) {
        number_id <- xml2::xml_attr(xml2::xml_find_first(number, "w:numId", .ns_ms), "val")
        if (is.na(number_id)) number_id <- xml2::xml_attr(
          inherited(id, "w:pPr/w:numPr/w:numId"), "val")
        level <- suppressWarnings(as.integer(xml2::xml_attr(
          xml2::xml_find_first(number, "w:ilvl", .ns_ms), "val")))
        item <- if (length(number_id) && !is.na(number_id) && number_id != "0")
          next_number(number_id, level, id)
        if (!is.null(item) && nzchar(item$label)) {
          own <- .ms_css(.ms_node_or_null(item$node, "w:pPr"), NULL, theme)
          own <- own[names(own) %in% c("margin-left", "text-indent")]
          # The list level sets the indent unless a closer style changes it.
          if (direct || distance(id, "w:pPr/w:ind") > distance(id, "w:pPr/w:numPr"))
            css <- .ms_css_merge(own, css)
          else if (!is.null(inherited(id, "w:pPr/w:ind")))
            own <- .ms_css(xml2::xml_parent(inherited(id, "w:pPr/w:ind")), NULL, theme)
          indent <- if ("text-indent" %in% names(css)) css[["text-indent"]] else
            if ("text-indent" %in% names(own)) own[["text-indent"]] else ""
          room <- if (startsWith(indent, "-")) sub("^-", "", indent) else "0"
          content <- sprintf('<span class="num" style="min-width:%s">%s&nbsp;</span>%s',
                             room, .ms_escape(item$label), content)
        }
      }
    } else {
      size <- .ms_css(NULL, .ms_node_or_null(node, "w:pPr/w:rPr"), theme)
      css <- .ms_css_merge(css, size[names(size) == "font-size"])
      content <- "<br>"
    }
    if (length(cell_css)) css <- .ms_css_merge(cell_css, css)
    sprintf('<div class="p %s"%s%s%s>%s</div>', style_class(id),
      if (length(css)) sprintf(' style="%s"', .ms_escape(.ms_css_text(css))) else "",
      if (flag("w:keepNext") || flag("w:outlineLvl[@w:val < 9]")) " data-keep" else "",
      if (flag("w:pageBreakBefore")) " data-new" else "", content)
  }
  table <- function(node) {
    style <- xml2::xml_attr(xml2::xml_find_first(node, "w:tblPr/w:tblStyle", .ns_ms), "val")
    if (is.na(style)) {
      style <- ids[is_default & kinds %in% "table"]
      style <- if (length(style)) style[[1L]] else ""
    }
    edges <- c("top", "bottom", "left", "right", "insideH", "insideV")
    border <- function(edge, own, inherited_path) {
      found <- .ms_node_or_null(node, paste0(own, edge))
      if (is.null(found)) found <- inherited(style, paste0(inherited_path, edge))
      if (is.null(found)) "none" else .ms_border_css(found)
    }
    lines <- vapply(edges, border, character(1), own = "w:tblPr/w:tblBorders/w:",
                    inherited_path = "w:tblPr/w:tblBorders/w:")
    first_row <- inherited(style, "w:tblStylePr[@w:type='firstRow']")
    first_css <- if (!is.null(first_row)) .ms_css(NULL,
      .ms_node_or_null(first_row, "w:rPr"), theme) else character()
    first_fill <- if (!is.null(first_row)) .ms_fill(xml2::xml_attr(
      xml2::xml_find_first(first_row, "w:tcPr/w:shd", .ns_ms), "fill"))
    base <- character()
    for (row in rev(chain(style))) base <- .ms_css_merge(base,
      .ms_css(.ms_node_or_null(styles[[row]], "w:pPr"), NULL, theme))
    widths <- suppressWarnings(as.numeric(xml2::xml_attr(xml2::xml_find_all(
      node, "w:tblGrid/w:gridCol", .ns_ms), "w")))
    margin <- function(side, default) {
      found <- .ms_node_or_null(node, paste0("w:tblPr/w:tblCellMar/w:", side))
      if (is.null(found)) found <- inherited(style, paste0("w:tblPr/w:tblCellMar/w:", side))
      value <- if (is.null(found)) default else
        suppressWarnings(as.numeric(xml2::xml_attr(found, "w")))
      sprintf("%.1fpt", if (is.finite(value)) value / 20 else default / 20)
    }
    padding <- paste(margin("top", 0), margin("right", 108), margin("bottom", 0),
                     margin("left", 108))
    rows <- xml2::xml_find_all(node, "w:tr | w:sdt/w:sdtContent/w:tr", .ns_ms)
    html <- vapply(seq_along(rows), function(i) {
      cells <- xml2::xml_find_all(rows[[i]], "w:tc | w:sdt/w:sdtContent/w:tc", .ns_ms)
      header <- !is.null(.ms_node_or_null(rows[[i]], paste0(
        "w:trPr/w:tblHeader[not(@w:val='0' or @w:val='false')]")))
      height <- .ms_node_or_null(rows[[i]], "w:trPr/w:trHeight")
      tall <- if (is.null(height)) NA else
        suppressWarnings(as.numeric(xml2::xml_attr(height, "val"))) / 20
      skipped <- suppressWarnings(as.integer(xml2::xml_attr(xml2::xml_find_first(
        rows[[i]], "w:trPr/w:gridBefore", .ns_ms), "val")))
      body <- vapply(seq_along(cells), function(j) {
        cell <- cells[[j]]
        span <- suppressWarnings(as.integer(xml2::xml_attr(
          xml2::xml_find_first(cell, "w:tcPr/w:gridSpan", .ns_ms), "val")))
        merge <- .ms_node_or_null(cell, "w:tcPr/w:vMerge")
        merge <- if (is.null(merge)) "" else
          if (xml2::xml_attr(merge, "val") %in% "restart") "start" else "more"
        side <- function(edge, fallback) {
          own <- .ms_node_or_null(cell, paste0("w:tcPr/w:tcBorders/w:", edge))
          if (is.null(own)) fallback else .ms_border_css(own)
        }
        css <- c(
          "border-top" = side("top", lines[[if (i == 1L) "top" else "insideH"]]),
          "border-bottom" = side("bottom",
            lines[[if (i == length(rows)) "bottom" else "insideH"]]),
          "border-left" = side("left", lines[[if (j == 1L) "left" else "insideV"]]),
          "border-right" = side("right",
            lines[[if (j == length(cells)) "right" else "insideV"]]),
          padding = padding)
        # Transparent edges let the neighbouring cell draw the shared line.
        css <- css[css != "none"]
        fill <- .ms_fill(xml2::xml_attr(xml2::xml_find_first(cell, "w:tcPr/w:shd", .ns_ms), "fill"))
        if (is.null(fill) && i == 1L) fill <- first_fill
        if (!is.null(fill)) css[["background"]] <- fill
        if (i == 1L) css <- .ms_css_merge(css, first_css)
        align <- xml2::xml_attr(xml2::xml_find_first(cell, "w:tcPr/w:vAlign", .ns_ms), "val")
        css[["vertical-align"]] <- if (align %in% "center") "middle" else
          if (align %in% "bottom") "bottom" else "top"
        sprintf('<td%s%s style="%s">%s</td>',
          if (is.finite(span)) sprintf(' colspan="%d"', span) else "",
          if (nzchar(merge)) sprintf(' data-merge="%s"', merge) else "",
          .ms_escape(.ms_css_text(css)),
          blocks(xml2::xml_children(cell), base))
      }, character(1))
      sprintf("<tr%s%s>%s%s</tr>", if (header) " data-head" else "",
        if (is.finite(tall)) sprintf(' style="height:%.1fpt"', tall) else "",
        if (is.finite(skipped)) sprintf('<td colspan="%d"></td>', skipped) else "",
        paste(body, collapse = ""))
    }, character(1))
    align <- xml2::xml_attr(xml2::xml_find_first(node, "w:tblPr/w:jc", .ns_ms), "val")
    indent <- suppressWarnings(as.numeric(xml2::xml_attr(xml2::xml_find_first(
      node, "w:tblPr/w:tblInd", .ns_ms), "w")))
    kind <- xml2::xml_attr(xml2::xml_find_first(node, "w:tblPr/w:tblW", .ns_ms), "type")
    share <- xml2::xml_attr(xml2::xml_find_first(node, "w:tblPr/w:tblW", .ns_ms), "w")
    room <- (page$width - page$left - page$right) / 20
    total <- sum(widths) / 20
    size <- if (kind %in% "pct") {
      value <- suppressWarnings(as.numeric(sub("%", "", share)))
      sprintf("width:%.1f%%;", if (grepl("%", share)) value else value / 50)
    } else if (length(widths) && all(is.finite(widths)) && sum(widths) > 0)
      sprintf("width:%.1fpt;", if (total > 1.25 * room) room else total) else ""
    sprintf('<table style="%s%s"><colgroup>%s</colgroup><tbody>%s</tbody></table>', size,
      if (align %in% "center") "margin-left:auto;margin-right:auto" else
        if (align %in% c("right", "end")) "margin-left:auto" else
        if (is.finite(indent)) sprintf("margin-left:%.1fpt", indent / 20) else "",
      paste(sprintf('<col style="width:%.2f%%">', 100 * widths[is.finite(widths)] /
        max(1, sum(widths[is.finite(widths)]))), collapse = ""), paste(html, collapse = ""))
  }
  blocks <- function(nodes, cell_css = NULL) paste(vapply(seq_along(nodes), function(i)
    switch(xml2::xml_name(nodes[[i]]), p = paragraph(nodes[[i]], cell_css),
      tbl = table(nodes[[i]]),
      sdt = blocks(xml2::xml_find_all(nodes[[i]], "w:sdtContent/*", .ns_ms), cell_css), ""),
    character(1)), collapse = "\n")

  settings_path <- file.path(directory, "word", "settings.xml")
  even_odd <- file.exists(settings_path) && grepl("<w:evenAndOddHeaders(/| w:val=\"(1|true)\")",
    .ms_read_text(settings_path))
  use_part("document.xml")
  body_targets <- targets
  part_html <- new.env(parent = emptyenv())
  margin_part <- function(id) {
    part <- unname(body_targets[id])
    path <- file.path(directory, "word", part)
    if (is.na(part) || !file.exists(path)) return("")
    use_part(part)
    on.exit(targets <<- body_targets)
    blocks(xml2::xml_children(xml2::read_xml(path)))
  }
  body <- .ms_body_nodes(document)
  breaks <- xml2::xml_find_first(body, "w:pPr/w:sectPr", .ns_ms)
  break_at <- which(!is.na(xml2::xml_name(breaks)))
  final <- xml2::xml_find_first(document, "/w:document/w:body/w:sectPr", .ns_ms)
  sheet_of <- findInterval(seq_along(body) - 1L, break_at) + 1L
  current <- list()
  number <- function(section, attribute, default) {
    value <- suppressWarnings(as.numeric(xml2::xml_attr(
      xml2::xml_find_first(section, "w:pgMar", .ns_ms), attribute)))
    if (is.finite(value)) value / 20 else default
  }
  sheets <- vapply(seq_len(length(break_at) + 1L), function(sheet) {
    section <- if (sheet <= length(break_at)) breaks[[break_at[[sheet]]]] else final
    page <<- .ms_page(section)
    # A section without its own header repeats the previous one.
    for (kind in c("header", "footer")) for (type in c("default", "first", "even")) {
      id <- xml2::xml_attr(xml2::xml_find_first(section, sprintf(
        "w:%sReference[@w:type='%s']", kind, type), .ns_ms), "id")
      if (!is.na(id)) current[[paste(kind, type)]] <<- margin_part(id)
    }
    margins <- vapply(names(current), function(name) sprintf(
      '<div class="hf" data-part="%s">%s</div>', name, current[[name]]), character(1))
    title <- .ms_node_or_null(section, "w:titlePg")
    first <- !is.null(title) && !xml2::xml_attr(title, "val") %in% c("0", "false")
    type <- xml2::xml_attr(xml2::xml_find_first(section, "w:type", .ns_ms), "val")
    sprintf(paste0('<section data-w="%.1f" data-h="%.1f" data-t="%.1f" data-r="%.1f" ',
      'data-b="%.1f" data-l="%.1f" data-hd="%.1f" data-ft="%.1f"%s%s%s>%s',
      '<div class="flow">%s</div></section>'),
      page$width / 20, page$height / 20, abs(page$top) / 20, page$right / 20,
      abs(page$bottom) / 20, page$left / 20, number(section, "header", 36),
      number(section, "footer", 36), if (first) " data-first" else "",
      if (even_odd) " data-even" else "",
      if (type %in% "continuous") " data-continue" else "",
      paste(margins, collapse = ""), blocks(body[sheet_of == sheet]))
  }, character(1))
  script <- system.file("app", "www", "quipu-pages.js", package = "QuipuDocs")
  html <- paste0('<!DOCTYPE html><html><head><meta charset="utf-8"><style>',
    "body{margin:0;background:#dfe4e7}#bar{position:sticky;top:0;z-index:9;display:flex;",
    "gap:14px;align-items:center;justify-content:center;padding:7px;background:#fff;",
    "font:13px sans-serif;color:#4b5b65;border-bottom:1px solid #ccd5da}#bar button{",
    "font:600 13px sans-serif;color:#fff;background:#286a8a;border:0;border-radius:6px;",
    "padding:7px 14px;cursor:pointer}section{display:none}.sheet{position:relative;",
    "background:#fff;margin:14px auto;box-shadow:0 1px 5px #0004;overflow:hidden}",
    ".area,.head,.foot{position:absolute}.p{position:relative;overflow-wrap:break-word;",
    "min-height:1em;box-sizing:border-box}.p span,.p i,.p sup,.p sub{text-indent:0}",
    "img{max-width:100%;vertical-align:bottom}sup,sub{font-size:65%;line-height:0}",
    ".crop{display:inline-block;position:relative;overflow:hidden;max-width:100%}",
    ".crop img{position:absolute;max-width:none}.block{display:block}.pin,.near{",
    "position:absolute}.pin,.near,.block,.float{line-height:0;font-size:0}.near img,.pin img{max-width:none}.shape{display:inline-block;",
    "box-sizing:border-box}.box{display:inline-block;box-sizing:border-box}.tab{",
    "display:inline-block;width:36pt}.num{display:inline-block}table{",
    "border-collapse:collapse;table-layout:fixed}td{overflow-wrap:break-word}",
    ".missing{display:inline-block;box-sizing:border-box;padding:12px;border:1px dashed #999;",
    "font:12px sans-serif;max-width:100%}", paste(rules, collapse = ""),
    "@media print{body{background:none;zoom:1!important}#bar{display:none}.sheet{margin:0;",
    "box-shadow:none;break-after:page}.sheet:last-child{break-after:auto}",
    "*{print-color-adjust:exact;-webkit-print-color-adjust:exact}}",
    '</style></head><body><div id="bar"><span>', .ms_escape(labels[["note"]]),
    "</span>", if (nzchar(labels[["print"]])) paste0('<button type="button" id="save">',
      .ms_escape(labels[["print"]]), "</button>"), "</div>", paste(sheets, collapse = "\n"), "<script>",
    paste(readLines(script, encoding = "UTF-8", warn = FALSE), collapse = "\n"),
    "</script></body></html>")
  .ms_write_text(html, output)
  invisible(output)
}
