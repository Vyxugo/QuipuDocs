# Build the manuscript templates and the example manuscript in inst/templates.
# They are original Quipu files with invented text; no publisher material.
# Run from the package root: Rscript dev/build_manuscript_templates.R

source(file.path("tests", "testthat", "helper-manuscript.R"), encoding = "UTF-8")

paragraph <- .ms_test_paragraph
target <- file.path("inst", "templates")

style <- function(id, name, ppr = "", rpr = "", based = "Normal") {
  sprintf(paste0('<w:style w:type="paragraph" w:styleId="%s"%s><w:name w:val="%s"/>%s',
    '<w:qFormat/><w:pPr>%s</w:pPr><w:rPr>%s</w:rPr></w:style>'), id,
    if (id == "Normal") ' w:default="1"' else "", name,
    if (id == "Normal") "" else sprintf('<w:basedOn w:val="%s"/>', based), ppr, rpr)
}
spacing <- function(before = 0, after = 0, line = 240) sprintf(
  '<w:spacing w:before="%d" w:after="%d" w:line="%d" w:lineRule="auto"/>',
  before * 20, after * 20, line)
font <- function(name) sprintf(
  '<w:rFonts w:ascii="%1$s" w:hAnsi="%1$s" w:eastAsia="%1$s" w:cs="%1$s"/>', name)
size <- function(points) sprintf('<w:sz w:val="%1$d"/><w:szCs w:val="%1$d"/>', points * 2)
colored <- function(value) sprintf('<w:color w:val="%s"/>', value)
center <- '<w:jc w:val="center"/>'
justified <- '<w:jc w:val="both"/>'
left <- '<w:jc w:val="left"/>'
bold <- "<w:b/>"
italic <- "<w:i/>"
keep <- "<w:keepNext/>"
indent <- function(left = 0, first = 0) sprintf(
  '<w:ind w:left="%d" w:%s="%d"/>', left, if (first < 0) "hanging" else "firstLine", abs(first))

# Double-spaced version most journals accept for a first submission.
submission <- paste0(
  style("Normal", "Normal", spacing(line = 480), paste0(font("Times New Roman"), size(12))),
  style("Title", "Title", paste0(keep, spacing(0, 12, 360), center), paste0(bold, size(14))),
  style("Authors", "Authors", paste0(spacing(0, 6, 360), center)),
  style("Affiliation", "Affiliation", paste0(spacing(0, 3), left), size(10)),
  style("Correspondence", "Correspondence", paste0(spacing(3, 12), left), size(10)),
  style("AbstractHeading", "Abstract heading", paste0(keep, spacing(12, 0, 480)), bold),
  style("Abstract", "Abstract", spacing(line = 480)),
  style("Keywords", "Keywords", spacing(0, 12, 480)),
  style("Heading1", "heading 1", paste0(keep, spacing(12, 0, 480), '<w:outlineLvl w:val="0"/>'), bold),
  style("Heading2", "heading 2", paste0(keep, spacing(6, 0, 480), '<w:outlineLvl w:val="1"/>'), paste0(bold, italic)),
  style("Heading3", "heading 3", paste0(keep, spacing(6, 0, 480), '<w:outlineLvl w:val="2"/>'), italic),
  style("BodyText", "Body Text", paste0(spacing(line = 480), indent(0, 720))),
  style("Equation", "Equation", paste0(spacing(6, 6), center)),
  style("Figure", "Figure", paste0(keep, spacing(12, 6), center)),
  style("FigureCaption", "Figure caption", spacing(0, 12, 360)),
  style("TableCaption", "Table caption", paste0(keep, spacing(12, 4, 360))),
  style("TableBody", "Table body", paste0(spacing(2, 2), left), size(10)),
  style("TableNote", "Table note", spacing(4, 12), size(10)),
  style("ReferencesHeading", "References heading", paste0(keep, spacing(12, 0, 480)), bold),
  style("References", "References", paste0(spacing(line = 480), indent(720, -720))))

# Compact version that reads like a published article.
article <- paste0(
  style("Normal", "Normal", spacing(line = 264), paste0(font("Cambria"), size(10))),
  style("Title", "Title", paste0(keep, spacing(6, 8), left), paste0(font("Calibri"), bold, colored("0B5D66"), size(18))),
  style("Authors", "Authors", paste0(spacing(0, 4), left), paste0(bold, size(11))),
  style("Affiliation", "Affiliation", paste0(spacing(0, 1), left), size(8)),
  style("Correspondence", "Correspondence", paste0(spacing(2, 10), left), size(8)),
  style("AbstractHeading", "Abstract heading", paste0(keep, spacing(8, 3)), paste0(font("Calibri"), bold, colored("0B5D66"), size(12))),
  style("Abstract", "Abstract", paste0(spacing(line = 264), justified), size(9)),
  style("Keywords", "Keywords", spacing(4, 10), size(9)),
  style("Heading1", "heading 1", paste0(keep, spacing(12, 4), '<w:outlineLvl w:val="0"/>'), paste0(font("Calibri"), bold, colored("0B5D66"), size(13))),
  style("Heading2", "heading 2", paste0(keep, spacing(8, 3), '<w:outlineLvl w:val="1"/>'), paste0(font("Calibri"), bold, size(11))),
  style("Heading3", "heading 3", paste0(keep, spacing(6, 2), '<w:outlineLvl w:val="2"/>'), paste0(font("Calibri"), italic, size(11))),
  style("BodyText", "Body Text", paste0(spacing(0, 4, 264), justified)),
  style("Equation", "Equation", paste0(spacing(4, 4), center)),
  style("Figure", "Figure", paste0(keep, spacing(8, 4), center)),
  style("FigureCaption", "Figure caption", paste0(spacing(0, 10), left), size(9)),
  style("TableCaption", "Table caption", paste0(keep, spacing(10, 4), left), size(9)),
  style("TableBody", "Table body", paste0(spacing(1, 1), left), size(8)),
  style("TableNote", "Table note", paste0(spacing(3, 10), left), size(8)),
  style("ReferencesHeading", "References heading", paste0(keep, spacing(12, 4)), paste0(font("Calibri"), bold, colored("0B5D66"), size(13))),
  style("References", "References", paste0(spacing(0, 2), indent(360, -360)), size(8)))

# Layout similar to the one Frontiers asks for: Letter page, single spacing with
# space between paragraphs, bold headings, numbered lines and gridded tables.
frontiers <- paste0(
  style("Normal", "Normal", spacing(6, 12), paste0(font("Times New Roman"), size(12))),
  style("Title", "Title", paste0(keep, spacing(12, 18), center), paste0(bold, size(16))),
  style("Authors", "Authors", spacing(12, 12), bold),
  style("Affiliation", "Affiliation", spacing(0, 6)),
  style("Correspondence", "Correspondence", spacing(6, 12)),
  style("AbstractHeading", "Abstract heading", paste0(keep, spacing(12, 6)), bold),
  style("Abstract", "Abstract", spacing(6, 12)),
  style("Keywords", "Keywords", spacing(0, 12), bold),
  style("Heading1", "heading 1", paste0(keep, spacing(12, 12), '<w:outlineLvl w:val="0"/>'), bold),
  style("Heading2", "heading 2", paste0(keep, spacing(12, 10), '<w:outlineLvl w:val="1"/>'), bold),
  style("Heading3", "heading 3", paste0(keep, spacing(2, 6), '<w:outlineLvl w:val="2"/>'), bold),
  style("BodyText", "Body Text", spacing(6, 12)),
  style("Equation", "Equation", paste0(spacing(6, 12), center)),
  style("Figure", "Figure", paste0(keep, spacing(12, 6), center)),
  style("FigureCaption", "Figure caption", spacing(6, 12)),
  style("TableCaption", "Table caption", paste0(keep, spacing(12, 6))),
  style("TableBody", "Table body", paste0(spacing(3, 3), left), size(10)),
  style("TableNote", "Table note", spacing(6, 12), size(10)),
  style("ReferencesHeading", "References heading", paste0(keep, spacing(12, 12)), bold),
  style("References", "References", paste0(spacing(0, 6), indent(360, -360))))

caption <- function(style, label, text) paste0('<w:p><w:pPr><w:pStyle w:val="', style,
  '"/></w:pPr><w:r><w:rPr><w:b/></w:rPr><w:t xml:space="preserve">', label,
  ' </w:t></w:r><w:r><w:t>', text, "</w:t></w:r></w:p>")
cell <- function(text, header, style = NULL) paste0("<w:tc><w:tcPr>",
  if (header) '<w:tcBorders><w:bottom w:val="single" w:sz="4" w:space="0" w:color="auto"/></w:tcBorders>',
  "</w:tcPr>", paragraph(text, style, bold = header), "</w:tc>")
table <- function(rows, ruled = TRUE, style = NULL) paste0(
  '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>',
  if (ruled) paste0('<w:top w:val="single" w:sz="8" w:space="0" w:color="auto"/>',
    '<w:bottom w:val="single" w:sz="8" w:space="0" w:color="auto"/>')
  else paste0("<w:", c("top", "left", "bottom", "right", "insideH", "insideV"),
    ' w:val="single" w:sz="4" w:space="0" w:color="auto"/>', collapse = ""),
  '</w:tblBorders><w:tblCellMar><w:left w:w="108" w:type="dxa"/>',
  '<w:right w:w="108" w:type="dxa"/></w:tblCellMar></w:tblPr><w:tblGrid>',
  strrep('<w:gridCol w:w="3000"/>', length(rows[[1]])), "</w:tblGrid>",
  paste(vapply(seq_along(rows), function(i) paste0("<w:tr>", paste(vapply(rows[[i]],
    cell, character(1), header = ruled && i == 1L, style = style), collapse = ""),
    "</w:tr>"), character(1)), collapse = ""), "</w:tbl>")

sample_text <- paste("Write the text of this section here. This sentence only shows",
  "the font, the spacing and the indentation that Quipu gives to normal paragraphs.")
guide <- function(ruled = TRUE) c(
  paragraph("Title of the article", "Title"),
  paragraph("First Author, Second Author", "Authors"),
  paragraph("Department, Institution, City, Country", "Affiliation"),
  paragraph("Corresponding author: name@example.org", "Correspondence"),
  paragraph("Abstract", "AbstractHeading"), paragraph(sample_text, "Abstract"),
  paragraph("Keywords: first; second; third", "Keywords"),
  paragraph("Introduction", "Heading1"), paragraph(sample_text, "BodyText"),
  paragraph("Materials and methods", "Heading1"), paragraph("Study site", "Heading2"),
  paragraph(sample_text, "BodyText"), paragraph("Design", "Heading3"),
  paragraph(sample_text, "BodyText"),
  caption("TableCaption", "Table 1.", "Example of a table."),
  table(list(c("Treatment", "Value"), c("A", "1"), c("B", "2")), ruled, "TableBody"),
  paragraph("Note. Explain the abbreviations here.", "TableNote"),
  caption("FigureCaption", "Figure 1.", "Example of a figure."),
  paragraph("References", "ReferencesHeading"),
  paragraph("Author, A. (2020). Title of the article. Journal, 1, 1-2.", "References"))

footer <- paste0('<w:ftr NAMESPACES><w:p><w:pPr>', center, spacing(), "</w:pPr>",
  paste0('<w:r><w:fldChar w:fldCharType="begin"/></w:r><w:r><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r>',
    '<w:r><w:fldChar w:fldCharType="separate"/></w:r><w:r><w:t>1</w:t></w:r><w:r><w:fldChar w:fldCharType="end"/></w:r>'),
  "</w:p></w:ftr>")
save_document <- function(name, blocks, styles, margin, extra = "", numbered = TRUE,
                          page = c(11906, 16838), image = NULL) {
  section <- paste0(if (numbered) '<w:footerReference w:type="default" r:id="rId9"/>',
    sprintf('<w:pgSz w:w="%d" w:h="%d"/>', page[[1]], page[[2]]), sprintf(paste0('<w:pgMar w:top="%1$d" w:right="%1$d" ',
      'w:bottom="%1$d" w:left="%1$d" w:header="708" w:footer="708" w:gutter="0"/>'), margin), extra)
  file <- .ms_test_docx(blocks, styles, section,
    parts = if (numbered) list(footer1.xml = footer) else list(),
    relations = if (numbered) paste0('<Relationship Id="rId9" Type="http://schemas.openxmlformats.org/',
      'officeDocument/2006/relationships/footer" Target="footer1.xml"/>') else "",
    types = if (numbered) paste0('<Override PartName="/word/footer1.xml" ContentType="application/vnd.',
      'openxmlformats-officedocument.wordprocessingml.footer+xml"/>') else "")
  if (!is.null(image)) file <- add_image(file, image)
  stopifnot(file.copy(file, file.path(target, name), overwrite = TRUE))
}
# Store the picture that the document cites as rId20.
add_image <- function(file, image) {
  directory <- tempfile()
  dir.create(file.path(directory, "word", "media"), recursive = TRUE)
  zip::unzip(file, exdir = directory)
  file.copy(image, file.path(directory, "word", "media", "figure1.png"))
  edit <- function(part, from, to) {
    path <- file.path(directory, part)
    text <- readChar(path, file.size(path), useBytes = TRUE)
    writeBin(charToRaw(sub(from, paste0(to, from), text, fixed = TRUE)), path)
  }
  edit("word/_rels/document.xml.rels", "</Relationships>", paste0(
    '<Relationship Id="rId20" Type="http://schemas.openxmlformats.org/officeDocument/',
    '2006/relationships/image" Target="media/figure1.png"/>'))
  edit("[Content_Types].xml", "<Override", '<Default Extension="png" ContentType="image/png"/>')
  output <- tempfile(fileext = ".docx")
  zip::zip(output, list.files(directory, recursive = TRUE, all.files = TRUE),
           root = directory, mode = "mirror")
  output
}
save_document("manuscript_submission.docx", guide(), submission, 1440,
              '<w:lnNumType w:countBy="1" w:restart="continuous"/>')
save_document("manuscript_article.docx", guide(), article, 1134)

save_document("manuscript_frontiers.docx", guide(ruled = FALSE), frontiers, 1180,
              '<w:lnNumType w:countBy="1" w:restart="continuous"/>', page = c(12240, 15840))

# An ordinary manuscript about germination, with no styles, to try the section.
# Authors, places, values and references are invented.
levels_nacl <- c(0, 125, 250, 375, 500)
chart <- tempfile(fileext = ".png")
grDevices::png(chart, width = 1500, height = 850, res = 200)
graphics::par(mar = c(4, 4, .6, .6))
graphics::matplot(levels_nacl, cbind(c(96, 93, 84, 66, 41), c(94, 86, 65, 38, 14)),
  type = "b", pch = 19, lty = 1, lwd = 2, col = c("#0B5D66", "#D6A52C"), ylim = c(0, 100),
  xlab = "NaCl (mM)", ylab = "Germination (%)")
graphics::legend("bottomleft", c("Accession A", "Accession B"), pch = 19, lty = 1,
  col = c("#0B5D66", "#D6A52C"), bty = "n")
invisible(grDevices::dev.off())
picture <- paste0('<w:p><w:pPr><w:jc w:val="center"/></w:pPr><w:r><w:drawing><wp:inline>',
  '<wp:extent cx="4860000" cy="2754000"/><wp:docPr id="1" name="Figure 1" ',
  'descr="Germination of two invented accessions falls as salinity rises"/>',
  '<a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"><a:graphicData ',
  'uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic ',
  'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:nvPicPr>',
  '<pic:cNvPr id="1" name="figure1.png"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill>',
  '<a:blip r:embed="rId20"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr>',
  '<a:xfrm><a:off x="0" y="0"/><a:ext cx="4860000" cy="2754000"/></a:xfrm>',
  '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData>',
  '</a:graphic></wp:inline></w:drawing></w:r></w:p>')
math <- function(text) sprintf("<m:r><m:t>%s</m:t></m:r>", text)
equation <- paste0('<m:oMathPara><m:oMath>', math("GRP="), "<m:f><m:num>", math("g"),
  "</m:num><m:den>", math("n"), "</m:den></m:f>", math("\u00d7100"), "</m:oMath></m:oMathPara>")
p <- paragraph
example <- c(
  p("Germination of invented black grains under saline conditions", bold = TRUE, center = TRUE), p(),
  p("Ana Prueba\u00b9, Luis Ejemplo\u00b2 and Eva Muestra\u00b9*"),
  p("\u00b9 Faculty of Tests, University of Nowhere, Peru"),
  p("\u00b2 Institute of Samples, Invented City, Peru"),
  p("* Corresponding author: ana@example.org"), p(),
  p("Abstract", bold = TRUE),
  p(paste("Salinity limits the germination of many crops. This invented study compared two",
    "imaginary accessions of black grain under five concentrations of sodium chloride.",
    "Germination fell as salinity increased, and one accession kept higher values at every",
    "level. The numbers are not real; they only show how a manuscript is formatted.")),
  p("Keywords: germination; salinity; black grain; tolerance"), p(),
  p("1. Introduction", bold = TRUE),
  p(paste("Germination is one of the stages most sensitive to salt (Prueba, 2020). Accessions",
    "that germinate well in saline water are useful for dry areas with poor irrigation.")),
  p(paste("Information on black grains is scarce (Ejemplo and Muestra, 2021). The aim of this",
    "invented study was to compare the response of two accessions to rising salinity.")),
  p("2. Materials and methods", bold = TRUE),
  p("2.1 Plant material", bold = TRUE),
  p(paste("Seeds of two imaginary accessions, A and B, came from the germplasm bank of the",
    "University of Nowhere. They were cleaned and stored in paper bags before the test.")),
  p("2.2 Experimental design", bold = TRUE),
  p(paste("A completely randomized design with two accessions, five concentrations of sodium",
    "chloride (0, 125, 250, 375 and 500 mM) and four replicates of 30 seeds was used.")),
  p("2.3 Germination percentage", bold = TRUE),
  p("Germination was counted every day for eight days and calculated as follows:"),
  p("", extra = equation),
  p("where g is the number of germinated seeds and n is the number of seeds sown."),
  p("3. Results", bold = TRUE),
  p("3.1 Effect of salinity", bold = TRUE),
  p(paste("Germination decreased with salinity in both accessions (Table 1). The difference",
    "between them was small in water and large at the highest concentrations (Figure 1).")),
  p("Table 1. Germination percentage of two invented accessions under five concentrations of NaCl."),
  table(c(list(c("NaCl (mM)", "Accession A", "Accession B")),
    Map(function(x, a, b) as.character(c(x, a, b)), levels_nacl,
        c(96, 93, 84, 66, 41), c(94, 86, 65, 38, 14))), ruled = FALSE),
  p("Note. The values are not real."),
  picture,
  p("Figure 1. Germination of two invented accessions as the concentration of NaCl increases."),
  p("4. Discussion", bold = TRUE),
  p(paste("Accession A kept a higher germination under salt, as described for other imaginary",
    "grains (Prueba, 2020). This suggests a better control of water uptake by the seed.")),
  p("5. Conclusion", bold = TRUE),
  p("Accession A is the more tolerant of the two and would be the first choice for new tests."),
  p("Funding", bold = TRUE), p("No funding was received for this invented work."),
  p("Conflict of interest", bold = TRUE), p("The authors declare no conflict of interest."),
  p("References", bold = TRUE),
  p("Ejemplo, L., and Muestra, E. (2021). Grains that do not exist. Journal of Tests, 2, 3-4."),
  p("Prueba, A. (2020). Salt and imaginary seeds. Journal of Tests, 1, 1-2."))
save_document("manuscript_example.docx", example,
  style("Normal", "Normal", spacing(0, 6), paste0(font("Calibri"), size(11))), 1440,
  numbered = FALSE, image = chart)
