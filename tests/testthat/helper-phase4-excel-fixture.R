# Phase 4 uses synthetic OOXML fixtures assembled offline. They deliberately
# scramble media and relationship orders so filename order cannot accidentally
# produce a passing cell association.

.phase4_fixture <- function(legacy = FALSE) {
  archivo <- tempfile(fileext = ".xlsx")
  carpeta <- tempfile("chasqui_xlsx_parts_")
  dir.create(carpeta)
  on.exit(unlink(carpeta, recursive = TRUE), add = TRUE)
  writexl::write_xlsx(list(oficios = data.frame(nombre = c("Ana", "Luis"),
                                                imagen = c(NA_character_, NA_character_)),
                           vacia = data.frame(nombre = "Sin fotografia")), archivo)
  utils::unzip(archivo, exdir = carpeta)
  ruta <- file.path(carpeta, "xl", "worksheets", "sheet1.xml")
  xml <- xml2::read_xml(ruta)
  sd <- xml2::xml_find_first(xml, ".//*[local-name()='sheetData']")
  rows <- xml2::xml_find_all(sd, "./*[local-name()='row']")
  for (n in 2:3) {
    r <- rows[vapply(rows, function(x) identical(xml2::xml_attr(x, "r"), as.character(n)), logical(1))]
    stopifnot(length(r) == 1)
    c <- xml2::xml_add_child(r[[1]], "c", r = paste0("B", n), vm = as.character(n - 1), t = "e")
    xml2::xml_set_text(xml2::xml_add_child(c, "v"), "#VALUE!")
  }
  r <- xml2::xml_add_child(sd, "row", r = "4")
  c <- xml2::xml_add_child(r, "c", r = "B4", vm = "3", t = "e")
  xml2::xml_set_text(xml2::xml_add_child(c, "v"), "#VALUE!")
  xml2::write_xml(xml, ruta)
  put <- function(file, content) {
    ruta <- file.path(carpeta, file)
    dir.create(dirname(ruta), recursive = TRUE, showWarnings = FALSE)
    writeLines(content, ruta, useBytes = TRUE)
  }
  put("xl/metadata.xml", paste0(
    '<metadata xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
    '<metadataTypes count="1"><metadataType name="XLRICHVALUE"/></metadataTypes>',
    '<futureMetadata name="XLRICHVALUE" count="3">',
    paste0('<bk><extLst><ext><rvb i="', 0:2, '"/></ext></extLst></bk>', collapse = ''),
    '</futureMetadata><valueMetadata count="3">',
    paste0('<bk><rc t="1" v="', 0:2, '"/></bk>', collapse = ''),
    '</valueMetadata></metadata>'))
  if (legacy) {
    put("xl/richData/richValueTypes.xml", paste0(
      '<rvTypes><types><type id="0" name="com.microsoft.excel.image" ',
      'structure="s_image"/></types></rvTypes>'))
    put("xl/richData/richValueStructure.xml", paste0(
      '<rvStruct><structures><structure id="s_image">',
      '<member name="imageRel" kind="rel"/>',
      '</structure></structures></rvStruct>'))
    put("xl/richData/richValue.xml", paste0(
      '<rvData><values><rv type="0"><v kind="rel">2</v></rv>',
      '<rv type="0"><v kind="rel">0</v></rv>',
      '<rv type="0"><v kind="rel">1</v></rv></values></rvData>'))
  } else {
    put("xl/richData/richValueStructure.xml", paste0(
      '<rvStructures xmlns="http://schemas.microsoft.com/office/spreadsheetml/2017/richdata">',
      '<s t="_localImage"><k n="CalcOrigin"/><k n="_rvRel:LocalImageIdentifier"/></s>',
      '</rvStructures>'))
    put("xl/richData/richValue.xml", paste0(
      '<rvData xmlns="http://schemas.microsoft.com/office/spreadsheetml/2017/richdata">',
      '<rv s="0"><v>5</v><v>2</v></rv>', # B2: slot 2 -> image3
      '<rv s="0"><v>5</v><v>0</v></rv>', # B3: slot 0 -> image1
      '<rv s="0"><v>5</v><v>1</v></rv>', # B4: slot 1 -> image2
      '</rvData>'))
  }
  put("xl/richData/richValueRel.xml", paste0(
    '<richValueRels xmlns="http://schemas.microsoft.com/office/spreadsheetml/2022/richvaluerel" ',
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">',
    '<rel r:id="rIdY"/><rel r:id="rIdZ"/><rel r:id="rIdX"/>',
    '</richValueRels>'))
  put("xl/richData/_rels/richValueRel.xml.rels", paste0(
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
    '<Relationship Id="rIdX" Target="../media/image3.png"/>',
    '<Relationship Id="rIdZ" Target="../media/image2.png"/>',
    '<Relationship Id="rIdY" Target="../media/image1.png"/>',
    '</Relationships>'))
  for (n in 1:3) {
    img <- magick::image_blank(width = 10L + n, height = 20L + n,
                               color = c("red", "green", "blue")[[n]])
    path <- file.path(carpeta, "xl", "media", paste0("image", n, ".png"))
    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
    magick::image_write(img, path, format = "png")
  }
  # An .xlsx is an OOXML ZIP with directory paths such as xl/workbook.xml.
  # zipr() defaults to "cherry-pick", which strips these paths when files
  # are supplied individually. Use "mirror" so the synthetic XLSX is valid.
  unlink(archivo)
  zip::zipr(archivo, files = list.files(carpeta, recursive = TRUE, all.files = TRUE),
            root = carpeta, include_directories = FALSE, mode = "mirror")
  entradas <- utils::unzip(archivo, list = TRUE)$Name
  stopifnot("xl/workbook.xml" %in% entradas,
            "xl/worksheets/sheet1.xml" %in% entradas,
            "xl/metadata.xml" %in% entradas)
  archivo
}
