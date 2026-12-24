# Quipu regression tests use the definitive API and contracts.

test_that("Word shape fixture remains a readable DOCX with document relationships", {
  file <- test_path("fixtures", "word_qr_shape.docx")
  expect_true(file.exists(file))
  archive <- utils::unzip(file, list = TRUE)$Name
  expect_true("word/document.xml" %in% archive)
  expect_true("[Content_Types].xml" %in% archive)
})

test_that("The PDF copy draws theme lines and avoids half-empty pages", {
  letter <- system.file("templates", "invitation_letter.docx", package = "QuipuDocs")
  file <- tempfile(fileext = ".docx")
  file.copy(letter, file)
  .quipu_internal(".prepare_docx_pdf_shapes")(file)
  read_part <- function(docx, part) {
    directory <- tempfile()
    dir.create(directory)
    zip::unzip(docx, exdir = directory)
    xml2::read_xml(file.path(directory, "word", part))
  }
  line <- xml2::xml_find_all(read_part(file, "footer1.xml"),
                             "//*[local-name()='spPr']/*[local-name()='ln']")
  expect_identical(xml2::xml_attr(line, "w"), "12700")

  heading <- sub("<w:p>", "<w:p><w:pPr><w:keepNext/></w:pPr>",
                 "<w:p><w:r><w:t>Abstract</w:t></w:r></w:p>", fixed = TRUE)
  long <- .ms_test_paragraph(strrep("invented words ", 60))
  short <- .ms_test_paragraph("Short text.")
  source <- .ms_test_docx(c(heading, long, heading, short))
  .quipu_internal(".prepare_docx_pdf_shapes")(source)
  kept <- xml2::xml_find_all(read_part(source, "document.xml"),
                              "//*[local-name()='keepNext']")
  expect_identical(xml2::xml_attr(kept, "val"), c("0", NA))
})

test_that("The PDF copy states the list and level of numbered headings", {
  heading <- function(id, base, numbering) sprintf(paste0(
    '<w:style w:type="paragraph" w:styleId="%s"><w:name w:val="%s"/><w:basedOn w:val="%s"/>',
    "<w:pPr><w:numPr>%s</w:numPr></w:pPr></w:style>"), id, id, base, numbering)
  level <- function(i) sprintf(paste0('<w:lvl w:ilvl="%d"><w:pPr>',
    '<w:ind w:left="567" w:hanging="567"/></w:pPr></w:lvl>'), i)
  source <- .ms_test_docx(.ms_test_paragraph("Plant material", "H2"),
    styles = .ms_test_styles(heading("H1", "Normal", '<w:numId w:val="4"/>'),
                             heading("H2", "H1", '<w:ilvl w:val="1"/>')),
    parts = list(numbering.xml = paste0("<w:numbering NAMESPACES>",
      '<w:abstractNum w:abstractNumId="7">', level(0), level(1), "</w:abstractNum>",
      '<w:num w:numId="4"><w:abstractNumId w:val="7"/></w:num></w:numbering>')))
  .quipu_internal(".prepare_docx_pdf_shapes")(source)
  directory <- tempfile()
  dir.create(directory)
  zip::unzip(source, exdir = directory)
  styles <- xml2::read_xml(file.path(directory, "word", "styles.xml"))
  value <- function(id, name, attribute = "val") xml2::xml_attr(xml2::xml_find_first(
    styles, sprintf("//w:style[@w:styleId='%s']//w:%s", id, name)), attribute)
  expect_identical(c(value("H1", "ilvl"), value("H1", "numId")), c("0", "4"))
  expect_identical(c(value("H2", "ilvl"), value("H2", "numId")), c("1", "4"))
  expect_identical(value("H2", "ind", "left"), "567")
})
