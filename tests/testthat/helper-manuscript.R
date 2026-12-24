# Build small DOCX files with fictitious text for manuscript tests.

.ms_test_paragraph <- function(text = "", style = NULL, bold = FALSE,
                               italic = FALSE, center = FALSE, size = NULL,
                               extra = "", color = NULL) {
  text <- gsub("&", "&amp;", text, fixed = TRUE)
  paste0("<w:p><w:pPr>",
    if (!is.null(style)) sprintf('<w:pStyle w:val="%s"/>', style),
    if (center) '<w:jc w:val="center"/>', "</w:pPr>",
    if (nzchar(text)) paste0("<w:r><w:rPr>", if (bold) "<w:b/>",
      if (italic) "<w:i/>",
      if (!is.null(color)) sprintf('<w:color w:val="%s"/>', color),
      if (!is.null(size)) sprintf('<w:sz w:val="%d"/>', size * 2),
      '</w:rPr><w:t xml:space="preserve">', text, "</w:t></w:r>"),
    extra, "</w:p>")
}

.ms_test_table <- function(cells = c("A", "B")) {
  paste0('<w:tbl><w:tblPr><w:tblW w:w="20000" w:type="dxa"/></w:tblPr><w:tblGrid>',
    paste(rep('<w:gridCol w:w="10000"/>', length(cells)), collapse = ""),
    "</w:tblGrid><w:tr>", paste0("<w:tc><w:p><w:r><w:t>", cells,
    "</w:t></w:r></w:p></w:tc>", collapse = ""), "</w:tr></w:tbl>")
}

.ms_test_equation <- '<m:oMath><m:r><m:t>a=b+c</m:t></m:r></m:oMath>'

.ms_test_styles <- function(...) {
  paste0('<w:style w:type="paragraph" w:default="1" w:styleId="Normal">',
    '<w:name w:val="Normal"/></w:style>', ...)
}

.ms_test_docx <- function(blocks, styles = .ms_test_styles(),
                          section = '<w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/>',
                          parts = list(), relations = "", types = "") {
  directory <- tempfile("quipu_ms_fixture_")
  dir.create(file.path(directory, "_rels"), recursive = TRUE)
  dir.create(file.path(directory, "word", "_rels"), recursive = TRUE)
  on.exit(unlink(directory, recursive = TRUE))
  put <- function(text, ...) {
    connection <- file(file.path(directory, ...), "wb")
    writeBin(charToRaw(enc2utf8(paste0(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>', text))), connection)
    close(connection)
  }
  namespaces <- paste(
    'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"',
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"',
    'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"',
    'xmlns:m="http://schemas.openxmlformats.org/officeDocument/2006/math"')
  office <- "application/vnd.openxmlformats-officedocument.wordprocessingml."
  put(paste0('<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">',
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>',
    '<Default Extension="xml" ContentType="application/xml"/>',
    '<Override PartName="/word/document.xml" ContentType="', office, 'document.main+xml"/>',
    '<Override PartName="/word/styles.xml" ContentType="', office, 'styles+xml"/>',
    types, "</Types>"), "[Content_Types].xml")
  relation <- "http://schemas.openxmlformats.org/officeDocument/2006/relationships/"
  package <- '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
  put(paste0(package, '<Relationship Id="rId1" Type="', relation,
    'officeDocument" Target="word/document.xml"/></Relationships>'), "_rels", ".rels")
  put(paste0(package, '<Relationship Id="rId1" Type="', relation,
    'styles" Target="styles.xml"/>', relations, "</Relationships>"),
    "word", "_rels", "document.xml.rels")
  put(paste0("<w:styles ", namespaces, ">", styles, "</w:styles>"), "word", "styles.xml")
  put(paste0("<w:document ", namespaces, "><w:body>", paste(blocks, collapse = ""),
    "<w:sectPr>", section, "</w:sectPr></w:body></w:document>"), "word", "document.xml")
  for (name in names(parts))
    put(sub("NAMESPACES", namespaces, parts[[name]], fixed = TRUE), "word", name)
  output <- tempfile("quipu_ms_", fileext = ".docx")
  zip::zip(output, list.files(directory, recursive = TRUE, all.files = TRUE),
           root = directory, mode = "mirror")
  output
}

.ms_long <- "This invented paragraph describes an imaginary experiment with enough words to be read as normal text."

# A careless author: no styles, headings only in bold, extra blank lines.
.ms_unstyled_blocks <- function() {
  p <- .ms_test_paragraph
  c(p("Effect of imaginary light on invented plants", bold = TRUE, center = TRUE), p(),
    p("Ana Prueba1, Luis Ejemplo2 and Eva Muestra1*"),
    p("1 Faculty of Tests, University of Nowhere, Peru"),
    p("2 Institute of Samples, Lima, Peru"), p("* Corresponding author: ana@example.org"), p(),
    p("Funding", bold = TRUE), p("No funding was received for this invented work."),
    p("Abstract", bold = TRUE), p(.ms_long), p("Keywords: light; plants; tests"),
    p("1. Introduction", bold = TRUE), p(.ms_long),
    p("2. Materials and methods", bold = TRUE), p("2.1 Study site", bold = TRUE), p(.ms_long),
    p("", extra = .ms_test_equation),
    p("3. Results and discussion", bold = TRUE), p(.ms_long),
    p("Table 1. Invented values."), .ms_test_table(), p("Note. Values are not real."),
    p("Table 1 shows that the invented values were similar among all the groups."),
    p("4. Conclusions", bold = TRUE), p(.ms_long),
    p("References", bold = TRUE), p("Prueba, A. (2020). An invented article. Journal of Tests, 1, 1-2."),
    p("Ejemplo, L. (2021). Another invented article. Journal of Tests, 2, 3-4."),
    p("Dear Editor,"), p("We submit our invented manuscript for consideration."))
}
