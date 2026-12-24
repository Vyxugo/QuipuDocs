.ms_journal_styles <- function() {
  style <- function(id, name, run = "")
    sprintf('<w:style w:type="paragraph" w:customStyle="1" w:styleId="%s"><w:name w:val="%s"/><w:rPr>%s</w:rPr></w:style>', id, name, run)
  .ms_test_styles(style("T1", "XYZ_1.1_title", '<w:sz w:val="40"/>'),
    style("A1", "XYZ_1.2_authors"), style("H1x", "XYZ_2.1_heading1", "<w:b/>"),
    style("P1", "XYZ_3.1_text"), style("R1", "XYZ_8.1_references"),
    style("B1", "XYZ_4.2_table_body"))
}

.ms_journal <- function(...) {
  p <- .ms_test_paragraph
  .ms_test_docx(c(p("Title", "T1"), p("Firstname Lastname, Firstname Lastname", "A1"),
    p("Abstract", bold = TRUE), p("A single paragraph.", color = "808080", italic = TRUE),
    p("1. Introduction", "H1x"), p(.ms_long, "P1"), p("References", "H1x"),
    p("Author 1, A. Title of the article. Journal 2020, 1, 2.", "R1"),
    sub("<w:p>", '<w:p><w:pPr><w:pStyle w:val="B1"/></w:pPr>',
        .ms_test_table(), fixed = TRUE)), styles = .ms_journal_styles(), ...)
}

.ms_document <- function(path) {
  directory <- tempfile(); dir.create(directory)
  zip::unzip(path, exdir = directory)
  xml2::read_xml(file.path(directory, "word", "document.xml"))
}
.ms_w <- c(w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main")
.ms_style_of <- function(document, text) {
  node <- xml2::xml_find_first(document,
    sprintf("//w:p[starts-with(string(.), '%s')]/w:pPr/w:pStyle", text), .ms_w)
  xml2::xml_attr(node, "val")
}

test_that("Named template styles are matched to manuscript parts", {
  journal <- read_journal_template(.ms_journal())
  style <- stats::setNames(journal$style, journal$role)
  expect_identical(style[["title"]], "XYZ_1.1_title")
  expect_identical(style[["heading1"]], "XYZ_2.1_heading1")
  expect_identical(style[["reference"]], "XYZ_8.1_references")
  expect_identical(style[["table_body"]], "XYZ_4.2_table_body")
  expect_true(attr(journal, "is_article"))
  letter <- .ms_test_docx(c(.ms_test_paragraph("Mr. Editor"),
    .ms_test_paragraph("The undersigned declares that this work is original.")))
  expect_false(attr(read_journal_template(letter), "is_article"))
})

test_that("Formatting applies journal styles and keeps all content", {
  source <- .ms_test_docx(.ms_unstyled_blocks())
  original <- tools::md5sum(source)
  output <- tempfile(fileext = ".docx")
  result <- format_manuscript(source, .ms_journal(), output)
  document <- .ms_document(output)
  expect_identical(.ms_style_of(document, "Effect of"), "T1")
  expect_identical(.ms_style_of(document, "1. Introduction"), "H1x")
  expect_identical(.ms_style_of(document, "Prueba, A."), "R1")
  expect_identical(unname(result$counts[c("tables", "equations")]), c(1L, 1L))
  text <- xml2::xml_text(document)
  expect_match(text, "Table 1 shows", fixed = TRUE)
  expect_false(grepl("Dear Editor", text, fixed = TRUE))
  expect_identical(tools::md5sum(source), original)
  grid <- as.numeric(xml2::xml_attr(xml2::xml_find_all(
    document, "//w:gridCol", .ms_w), "w"))
  expect_lte(sum(grid), 11906 - 2 * 1440 + 1)
})

test_that("Instruction formatting is not copied from template examples", {
  output <- tempfile(fileext = ".docx")
  format_manuscript(.ms_test_docx(.ms_unstyled_blocks()), .ms_journal(), output)
  directory <- tempfile(); dir.create(directory)
  zip::unzip(output, exdir = directory)
  styles <- paste(readLines(file.path(directory, "word", "styles.xml"),
                            warn = FALSE), collapse = "")
  expect_false(grepl("808080", styles, fixed = TRUE))
})

test_that("Corrected roles, styles and statement order are respected", {
  source <- .ms_test_docx(.ms_unstyled_blocks())
  parts <- read_manuscript(source)
  parts$role[parts$text == "2.1 Study site"] <- "body"
  output <- tempfile(fileext = ".docx")
  result <- format_manuscript(source, .ms_journal(), output, parts = parts,
    styles = c(reference = "XYZ_3.1_text"), declarations_last = TRUE)
  document <- .ms_document(output)
  expect_identical(.ms_style_of(document, "2.1 Study site"), "P1")
  expect_identical(.ms_style_of(document, "Prueba, A."), "P1")
  text <- xml2::xml_text(document)
  position <- function(value) regexpr(value, text, fixed = TRUE)[[1L]]
  expect_gt(position("No funding was"), position("4. Conclusions"))
  expect_lt(position("No funding was"), position("References"))
  expect_false("messages.manuscript_declarations_first" %in% result$notices$key)
  expect_error(format_manuscript(source, .ms_journal(), output,
    styles = c(body = "Missing")), class = "quipu_error")
})

test_that("Journal header drawings never reuse manuscript drawing ids", {
  header <- paste0('<w:hdr NAMESPACES><w:p><w:r><w:t>[Short title]</w:t></w:r><w:r><w:drawing>',
    '<wp:inline><wp:extent cx="10" cy="10"/><wp:docPr id="6" name="Logo"/>',
    '</wp:inline></w:drawing></w:r></w:p></w:hdr>')
  journal <- .ms_journal(
    section = '<w:headerReference w:type="default" r:id="rId9"/><w:pgSz w:w="11906" w:h="16838"/>',
    parts = list(header1.xml = header),
    relations = '<Relationship Id="rId9" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/header" Target="header1.xml"/>',
    types = '<Override PartName="/word/header1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml"/>')
  output <- tempfile(fileext = ".docx")
  result <- format_manuscript(.ms_test_docx(.ms_unstyled_blocks()), journal, output)
  directory <- tempfile(); dir.create(directory)
  zip::unzip(output, exdir = directory)
  installed <- list.files(file.path(directory, "word"), "^quipu_journal_.*xml$",
                          full.names = TRUE)
  expect_length(installed, 1L)
  id <- xml2::xml_attr(xml2::xml_find_first(xml2::read_xml(installed),
    "//*[local-name()='docPr']"), "id")
  expect_gt(as.numeric(id), 9e5)
  expect_true("messages.manuscript_header_placeholder" %in% result$notices$key)
})

test_that("Every manuscript label exists in the catalogues", {
  for (role in c(.quipu_internal(".manuscript_roles"), "table_body"))
    expect_type(translate_quipu(paste0("ui.manuscript.role.", role), "es"), "character")
  .expect_module_contract("manuscript_formatting",
    c("read_manuscript", "read_journal_template", "format_manuscript"))
})

test_that("Tables and figures move to the end with their captions and notes", {
  p <- .ms_test_paragraph
  source <- .ms_test_docx(c(p("Effect of imaginary light on plants", bold = TRUE),
    p("Abstract", bold = TRUE), p(.ms_long), p("Introduction", bold = TRUE), p(.ms_long),
    p("Table 1. First values."), .ms_test_table(c("T1", "x")), p("Note. Invented one."),
    p("Table 2. Second values."), .ms_test_table(c("T2", "y")), p("Closing paragraph. ", NULL),
    p("References", bold = TRUE), p("Prueba, A. (2020). An invented article. Journal, 1, 1-2.")))
  output <- tempfile(fileext = ".docx")
  result <- format_manuscript(source, .ms_journal(), output, objects_last = TRUE)
  document <- .ms_document(output)
  text <- xml2::xml_text(document)
  at <- vapply(c("Closing paragraph", "Prueba, A.", "Table 1.", "T1", "Note. Invented",
    "Table 2.", "T2"), function(value) regexpr(value, text, fixed = TRUE)[[1L]], integer(1))
  expect_true(all(at > 0L))
  expect_false(is.unsorted(at))
  expect_length(xml2::xml_find_all(document, "//w:pageBreakBefore", .ms_w), 2L)
  expect_identical(result$counts[["tables"]], 2L)
  expect_error(format_manuscript(source, .ms_journal(), output, objects_last = NA),
               class = "quipu_error")
})

test_that("Objects are grouped by caption number and position", {
  group <- .quipu_internal(".ms_object_groups")
  roles <- c("body", "figure", "figure_caption", "figure", "figure_caption", "figure_caption",
             "body", "table_caption", "table", "table_caption", "figure", "figure_caption")
  parts <- data.frame(block = 1:12, text = c("", "", "Figure 1", "", "Figure 2", "Figura 2",
    "", "Table 1", "", "Table 2", "", "Figure 9"))
  expect_identical(group(1:12, roles, parts), list(8:9, 10:11, 2:3, 4:6))
  expect_identical(group(1:4, rep(c("table_caption", "table"), 2),
    data.frame(block = 1:4, text = c("Table: a", "", "Table: b", ""))), list(1:2, 3:4))
})

test_that("The preview shows the text and escapes it", {
  p <- .ms_test_paragraph
  source <- .ms_test_docx(c(p("Title of &lt;script&gt; tests"), p(.ms_long), .ms_test_table()))
  page <- tempfile(fileext = ".html")
  .quipu_internal(".ms_preview_html")(source, page)
  html <- paste(readLines(page, encoding = "UTF-8", warn = FALSE), collapse = "")
  expect_match(html, "imaginary experiment", fixed = TRUE)
  expect_match(html, "<table ", fixed = TRUE)
  # The only script is the one that splits the document into sheets.
  expect_length(gregexpr("<script", html, fixed = TRUE)[[1L]], 1L)
  expect_match(html, "&amp;lt;script&amp;gt; tests", fixed = TRUE)
})

test_that("The preview keeps headers, page numbers and letterhead rules", {
  relation <- "http://schemas.openxmlformats.org/officeDocument/2006/relationships/"
  field <- function(kind) sprintf('<w:r><w:fldChar w:fldCharType="%s"/></w:r>', kind)
  header <- paste0('<w:hdr NAMESPACES><w:p><w:r><w:t>Invented University</w:t></w:r>',
    '<w:r><w:tab/></w:r>', field("begin"), "<w:r><w:instrText> PAGE </w:instrText></w:r>",
    field("separate"), "<w:r><w:t>77</w:t></w:r>", field("end"), "</w:p></w:hdr>")
  source <- .ms_test_docx(.ms_test_paragraph("Letter"),
    section = '<w:headerReference w:type="default" r:id="rId9"/><w:pgSz w:w="11906" w:h="16838"/>',
    parts = list(header1.xml = header),
    relations = sprintf('<Relationship Id="rId9" Type="%sheader" Target="header1.xml"/>', relation),
    types = '<Override PartName="/word/header1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml"/>')
  page <- tempfile(fileext = ".html")
  .quipu_internal(".ms_preview_html")(source, page)
  html <- paste(readLines(page, encoding = "UTF-8", warn = FALSE), collapse = "")
  expect_match(html, 'data-part="header default"', fixed = TRUE)
  expect_match(html, "Invented University", fixed = TRUE)
  expect_match(html, 'class="pg"', fixed = TRUE)
  expect_false(grepl(">77<", html, fixed = TRUE))
})

test_that("Direct formatting on journal styles and blank lines is respected", {
  p <- .ms_test_paragraph
  double <- function(xml) gsub("</w:pPr>",
    '<w:spacing w:line="480" w:lineRule="auto"/></w:pPr>', xml, fixed = TRUE)
  journal <- .ms_test_docx(c(p("Title", "T1"), p(), p("Firstname Lastname", "A1"),
    p("Abstract", bold = TRUE), p("A single paragraph."), p(),
    p("1. Introduction", "H1x"), double(p(.ms_long, "P1")), p(), p("References", "H1x"),
    p("Author 1, A. Title of the article. Journal 2020, 1, 2.", "R1")),
    styles = .ms_journal_styles())
  directory <- .quipu_internal(".ms_unpack")(journal)
  roles <- .quipu_internal(".ms_read_template")(directory)$roles
  expect_match(roles$body[["paragraph"]], 'w:line="480"', fixed = TRUE)
  expect_match(roles$authors[["paragraph"]], 'w:before="240"', fixed = TRUE)
  expect_match(roles$heading1[["paragraph"]], 'w:before="240"', fixed = TRUE)
})

test_that("Journal table rules and bold caption labels are applied", {
  ruled <- sub('<w:tblW w:w="20000" w:type="dxa"/>', paste0(
    '<w:tblW w:w="5000" w:type="dxa"/><w:tblBorders><w:top w:val="single" w:sz="8"/>',
    '<w:bottom w:val="single" w:sz="8"/></w:tblBorders>'), .ms_test_table(), fixed = TRUE)
  row <- regmatches(ruled, regexpr("<w:tr>.*</w:tr>", ruled))
  ruled <- sub("</w:tbl>", paste0(row, "</w:tbl>"), ruled, fixed = TRUE)
  caption <- paste0("<w:p><w:r><w:rPr><w:b/></w:rPr><w:t>Table 1. </w:t></w:r>",
                    "<w:r><w:t>An example of a table.</w:t></w:r></w:p>")
  p <- .ms_test_paragraph
  journal <- .ms_test_docx(c(p("Title", "T1"), p("Abstract", bold = TRUE), p(.ms_long),
    p("1. Introduction", "H1x"), p(.ms_long, "P1"), caption, ruled,
    p("References", "H1x"), p("Author 1, A. Title. Journal 2020, 1, 2.", "R1")),
    styles = .ms_journal_styles())
  # Google Docs marks ordinary rows with an explicit "not a header" flag.
  grid <- .ms_test_table(c("T1", "x"))
  body_row <- regmatches(grid, regexpr("<w:tr>.*</w:tr>", grid))
  body_row <- sub("<w:tr>", '<w:tr><w:trPr><w:tblHeader w:val="0"/></w:trPr>', body_row, fixed = TRUE)
  grid <- sub("</w:tbl>", paste0(body_row, body_row, "</w:tbl>"), grid, fixed = TRUE)
  source <- .ms_test_docx(c(p("Effect of imaginary light on plants", bold = TRUE),
    p("Abstract", bold = TRUE), p(.ms_long), p("Introduction", bold = TRUE), p(.ms_long),
    p("Table 1. First values."), grid, p("References", bold = TRUE),
    p("Prueba, A. (2020). An invented article. Journal, 1, 1-2.")))
  output <- tempfile(fileext = ".docx")
  format_manuscript(source, journal, output)
  document <- .ms_document(output)
  bold <- xml2::xml_text(xml2::xml_find_all(document,
    "//w:p[starts-with(string(.), 'Table 1.')]/w:r[w:rPr/w:b]", .ms_w))
  expect_identical(trimws(bold), "Table 1.")
  rules <- lengths(lapply(xml2::xml_find_all(document, "//w:tr", .ms_w), function(row)
    xml2::xml_find_all(row, "w:tc/w:tcPr/w:tcBorders/w:bottom", .ms_w)))
  expect_identical(rules, c(2L, 0L, 0L))
})

test_that("The included templates format the included manuscript", {
  included <- function(name) system.file("templates",
    paste0("manuscript_", name, ".docx"), package = "QuipuDocs", mustWork = TRUE)
  for (template in c("frontiers", "submission", "article")) {
    output <- tempfile(fileext = ".docx")
    result <- format_manuscript(included("example"), included(template), output)
    expect_true(file.exists(output))
    expect_identical(result$notices$key, "messages.manuscript_references")
  }
  roles <- read_manuscript(included("example"))$role
  expect_true(all(c("title", "authors", "abstract", "equation", "table",
    "table_caption", "figure", "figure_caption", "reference") %in% roles))
})

test_that("Captions without a number and the mentions linked to them are numbered", {
  p <- .ms_test_paragraph
  link <- function(word, anchor) sprintf(
    '<w:hyperlink w:anchor="%s"><w:r><w:t>%s</w:t></w:r></w:hyperlink>', anchor, word)
  run <- function(text) sprintf('<w:r><w:t xml:space="preserve">%s</w:t></w:r>', text)
  line <- function(...) paste0("<w:p>", ..., "</w:p>")
  blocks <- c(p("Effect of imaginary light on plants", bold = TRUE),
    p("Abstract", bold = TRUE), p(.ms_long), p("Introduction", bold = TRUE),
    line(run(paste(.ms_long, "It is shown in ")), link("Figure", "fig_b"), run(" and "),
         link("Figure", "fig_a"), run(", in Supplementary Table 2 and in "),
         link("Table", "tab_a"), run(".")),
    line(run(paste(.ms_long, "See also Figure."))),
    line(link("Figure", "fig_a"), run(": First invented map.")),
    line(link("Figure", "fig_b"), run(": Second invented map.")),
    line(link("Table", "tab_a"), run(": Invented values.")), .ms_test_table(),
    p("References", bold = TRUE), p("Prueba, A. (2020). An invented article. Journal, 1, 1-2."))
  source <- .ms_test_docx(blocks)
  journal <- system.file("templates", "manuscript_frontiers.docx", package = "QuipuDocs")
  text <- function(path) xml2::xml_text(xml2::xml_find_all(.ms_document(path), "//w:body/w:p", .ms_w))

  plain <- tempfile(fileext = ".docx")
  result <- format_manuscript(source, journal, plain)
  expect_true("Figure: First invented map." %in% text(plain))
  expect_identical(result$notices$detail[
    result$notices$key == "messages.manuscript_unnumbered"], "3")

  output <- tempfile(fileext = ".docx")
  result <- format_manuscript(source, journal, output, number_captions = TRUE)
  expect_true(all(c("Figure 1: First invented map.", "Figure 2: Second invented map.",
                    "Table 1: Invented values.") %in% text(output)))
  expect_true(any(grepl("in Figure 2 and Figure 1, in Supplementary Table 2 and in Table 1.",
                        text(output), fixed = TRUE)))
  detail <- stats::setNames(result$notices$detail, result$notices$key)
  expect_identical(detail[["messages.manuscript_citation_order"]], "Figure 2, Figure 1")
  expect_identical(detail[["messages.manuscript_unlinked_mentions"]], "1")
  marks <- xml2::xml_attr(xml2::xml_find_all(.ms_document(output), "//w:bookmarkStart", .ms_w), "name")
  expect_setequal(marks, c("fig_a", "fig_b", "tab_a"))
})

test_that("Contact tables are left out and working notes are reported", {
  p <- .ms_test_paragraph
  contact <- paste0("<w:tbl><w:tblPr/><w:tr><w:tc><w:p><w:r><w:t>ORCID</w:t></w:r></w:p></w:tc>",
    "<w:tc><w:p><w:r><w:t>email: ana@example.org</w:t></w:r></w:p></w:tc></w:tr></w:tbl>")
  make <- function(address) .ms_test_docx(c(p("Effect of imaginary light on plants", bold = TRUE),
    p("Ana Prueba, Luis Ensayo"), p(address), contact,
    p("Abstract", bold = TRUE), p(.ms_long), p("Introduction", bold = TRUE), p(.ms_long),
    p("Pendiente: agregar la cita de este dato."),
    p("References", bold = TRUE), p("Prueba, A. (2020). An invented article. Journal, 1, 1-2.")))
  source <- make("* Corresponding author: ana@example.org")
  parts <- read_manuscript(source)
  row <- grep("ORCID", parts$text)
  expect_identical(parts$role[row], "exclude")
  expect_identical(parts$status[row], "review")
  expect_identical(parts$status[grep("^Pendiente", parts$text)], "review")
  journal <- system.file("templates", "manuscript_frontiers.docx", package = "QuipuDocs")
  output <- tempfile(fileext = ".docx")
  result <- format_manuscript(source, journal, output)
  expect_true(all(c("messages.manuscript_excluded", "messages.manuscript_draft_notes") %in%
                    result$notices$key))
  text <- xml2::xml_text(.ms_document(output))
  expect_false(grepl("ORCID", text, fixed = TRUE))
  expect_true(grepl("Pendiente: agregar", text, fixed = TRUE))
  # The only address of the authors is never dropped.
  parts <- read_manuscript(make("Invented University, Peru"))
  expect_identical(parts$role[grep("ORCID", parts$text)], "other")
})

test_that("Headings, figures and long tables keep together across pages", {
  output <- tempfile(fileext = ".docx")
  on.exit(unlink(output))
  examples <- quipu_examples()
  format_manuscript(file.path(examples, "manuscript_example.docx"),
                    file.path(examples, "manuscript_article.docx"), output)
  document <- .ms_document(output)
  found <- function(path) xml2::xml_find_all(document, path, .ms_w)
  heading <- found("//w:body/w:p[contains(string(.), 'Introduction')][1]/w:pPr/*")
  expect_identical(xml2::xml_name(heading)[1:2], c("pStyle", "keepNext"))
  expect_length(found("//w:tbl/w:tr[1]/w:trPr/w:tblHeader"), 1L)
  expect_length(found("//w:tbl/w:tr[position()>1]/w:trPr/w:tblHeader"), 0L)
  expect_length(found("//w:body/w:tbl/w:tr[not(w:trPr/w:cantSplit)]"), 0L)
  expect_gt(length(found("//w:p[w:pPr/w:jc/@w:val='center' and .//*[local-name()='oMath']]")), 0L)
})

test_that("Header rows switched off by 'Google Docs' are repeated", {
  row <- paste0('<w:tr><w:trPr><w:cantSplit w:val="0"/><w:tblHeader w:val="0"/></w:trPr>',
                "<w:tc><w:p/></w:tc></w:tr>")
  table <- function(rows) xml2::xml_find_first(xml2::read_xml(paste0(
    '<w:body xmlns:w="', .ms_w, '"><w:tbl>', paste(rows, collapse = ""),
    "</w:tbl></w:body>")), "//w:tbl", .ms_w)
  marked <- function(node) length(xml2::xml_find_all(node, ".//w:tblHeader", .ms_w))
  long <- table(rep(row, 4))
  .ms_repeat_header(long)
  expect_identical(marked(long), 1L)
  expect_length(xml2::xml_find_all(long, "w:tr[1]/w:trPr/w:tblHeader[not(@w:val)]", .ms_w), 1L)
  # The author's own header rows are kept as they are.
  own <- table(c(rep(gsub('w:tblHeader w:val="0"', "w:tblHeader", row), 2), rep(row, 3)))
  .ms_repeat_header(own)
  expect_identical(marked(own), 2L)
})
