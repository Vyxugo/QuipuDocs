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

test_that("embedded images follow exact vm-to-richData-to-relationship chain", {
  x <- .phase4_fixture(); on.exit(unlink(x), add = TRUE)
  images <- leer_imagenes_excel(x, "oficios")
  expect_identical(images$source, rep("excel", 3))
  expect_identical(images$cell, c("B2", "B3", "B4"))
  expect_identical(basename(images$media_part), c("image3.png", "image1.png", "image2.png"))
  expect_identical(images$row, 2:4)
  expect_identical(images$column, rep(2L, 3))
  expect_identical(images$status, rep("available", 3))
  expect_true(all(is.na(images$local_path)))
  expect_true(all(grepl("oficios!B", images$resource_id, fixed = TRUE)))
  expect_identical(attr(images, "excel_range"), "A1:B4")
  expect_equal(nrow(leer_imagenes_excel(x, "vacia")), 0)
})

test_that("on-demand extraction selects the right original image regardless of file order", {
  x <- .phase4_fixture(); on.exit(unlink(x), add = TRUE)
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache), add = TRUE)
  images <- leer_imagenes_excel(x, "oficios", extraer = TRUE, cache_dir = cache)
  expect_identical(images$status, rep("ok", 3))
  expect_identical(images$mime, rep("image/png", 3))
  expect_identical(images$width, c(13L, 11L, 12L))
  expect_identical(images$height, c(23L, 21L, 22L))
  expect_true(all(file.exists(images$local_path)))
  images2 <- leer_imagenes_excel(x, "oficios", extraer = TRUE, cache_dir = cache)
  expect_identical(images2$local_path, images$local_path)
})

test_that("leer_datos retains rows with only embedded images and no data loss", {
  x <- .phase4_fixture(); on.exit(unlink(x), add = TRUE)
  tabla <- leer_datos(x, "oficios")
  expect_identical(nrow(tabla), 3L)
  expect_identical(tabla$nombre[1:2], c("Ana", "Luis"))
  expect_true(is.na(tabla$nombre[[3L]]))
  expect_true(all(is.na(tabla$imagen)))
  metadata <- attr(tabla, "chasqui_embedded_images")
  expect_identical(metadata$data_row, 1:3)
  expect_identical(attr(tabla, "chasqui_excel_rows"), 2:4)
  expect_identical(nrow(leer_datos(x, "vacia")), 1L)
})

test_that("missing or unsafe Excel resources fail closed without mapping by filename", {
  x <- .phase4_fixture(); on.exit(unlink(x), add = TRUE)
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache), add = TRUE)
  expect_error(leer_imagenes_excel(x, extraer = TRUE, cache_dir = tempdir()), "cache")
  expect_error(leer_imagenes_excel(tempfile(fileext = ".xlsx")), "not found")
  expect_identical(.xlsx_ruta_relativa("xl/richData/richValueRel.xml", "../media/image1.png"),
                   "xl/media/image1.png")
  expect_true(is.na(.xlsx_ruta_relativa("xl/richData/richValueRel.xml", "../../../../secret.png")))
  expect_true(is.na(.xlsx_ruta_relativa("xl/richData/richValueRel.xml", "https://evil.example/a.png")))
  expect_true(is.na(.xlsx_ruta_relativa("xl/richData/richValueRel.xml", "../media/../../secret.png")))
  expect_true(.xlsx_columna_indice("XFD1048576") == 16384L)
  expect_true(is.na(.xlsx_columna_indice("XFE1")))
})


test_that("legacy richValue with explicit image type also maps exact cells", {
  x <- .phase4_fixture(legacy = TRUE); on.exit(unlink(x), add = TRUE)
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache), add = TRUE)
  images <- leer_imagenes_excel(x, "oficios", extraer = TRUE, cache_dir = cache)
  expect_identical(images$cell, c("B2", "B3", "B4"))
  expect_identical(images$status, rep("ok", 3))
  expect_identical(images$width, c(13L, 11L, 12L))
})


test_that("ordinary Excel files and image URLs retain the original data behavior", {
  archivo <- tempfile(fileext = ".xlsx")
  on.exit(unlink(archivo), add = TRUE)
  writexl::write_xlsx(data.frame(nombre = c("Ana", "Luis"),
                                   imagen = c("https://example.org/a.png", "")), archivo)
  expect_equal(nrow(leer_imagenes_excel(archivo)), 0L)
  d <- leer_datos(archivo)
  expect_identical(nrow(d), 2L)
  expect_true(is.null(attr(d, "chasqui_embedded_images")))
  expect_identical(d$imagen[[1L]], "https://example.org/a.png")
})
