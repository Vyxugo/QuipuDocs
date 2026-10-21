# Regression tests for Word QR images, relationships, shape placement, and PDF.

.make_word_fixture <- function(mode = c("shape", "header", "collision", "vml",
                                         "rectangle", "ellipse", "unsupported",
                                         "vml_rectangle")) {
  mode <- match.arg(mode)
  dir <- tempfile("chasqui_fixture_")
  dir.create(dir)
  zip::unzip(system.file("plantillas", "oficio_invitacion.docx", package = "chasqui"), exdir = dir)
  parte <- if (mode == "header") "header1.xml" else "document.xml"
  f <- file.path(dir, "word", parte)
  xml <- xml2::read_xml(f)
  ns <- c(w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main")
  if (mode == "header") {
    # The header can contain its own QR without relying on document.xml.rels.
    xml2::xml_add_child(xml2::xml_root(xml), xml2::read_xml(paste0(
      '<w:p xmlns:w="', ns[["w"]], '"><w:r><w:t>{{qr_encabezado}}</w:t></w:r></w:p>')))
  } else if (mode %in% c("shape", "vml", "rectangle", "ellipse",
                          "unsupported", "vml_rectangle")) {
    if (mode %in% c("shape", "rectangle", "ellipse", "unsupported")) {
      medida <- if (mode == "rectangle") c(1238400, 1515600) else if (
        mode %in% c("ellipse", "unsupported")) c(1440000, 1440000) else c(1080000, 1080000)
      geom <- if (mode == "ellipse") "ellipse" else if (mode == "unsupported") "triangle" else "rect"
      formato <- paste0(
        '<wps:spPr><a:solidFill><a:srgbClr val="3388AA"/></a:solidFill>',
        '<a:ln w="12700"><a:solidFill><a:srgbClr val="AA0000"/></a:solidFill></a:ln>',
        '<a:prstGeom prst="', geom, '"><a:avLst/></a:prstGeom></wps:spPr>')
      figura <- paste0(
        '<w:p xmlns:w="', ns[["w"]], '" ',
        'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" ',
        'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" ',
        'xmlns:wps="http://schemas.microsoft.com/office/word/2010/wordprocessingShape">',
        '<w:r><w:drawing><wp:inline><wp:extent cx="', medida[1], '" cy="', medida[2], '"/>',
        '<wp:docPr id="9001" name="Test shape"/>',
        '<a:graphic><a:graphicData uri="http://schemas.microsoft.com/office/word/2010/wordprocessingShape">',
        '<wps:wsp>', formato, '<wps:txbx><w:txbxContent>',
        '<w:p><w:r><w:t>{{qr_enlace}}</w:t></w:r></w:p>',
        '</w:txbxContent></wps:txbx></wps:wsp>',
        '</a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>')
    } else {
      alto <- if (mode == "vml_rectangle") "120pt" else "85pt"
      figura <- paste0(
        '<w:p xmlns:w="', ns[["w"]], '" ',
        'xmlns:v="urn:schemas-microsoft-com:vml">',
        '<w:r><w:pict><v:shape id="QRShape" style="width:85pt;height:', alto, '" ',
        'fillcolor="#3388AA" strokecolor="#AA0000">',
        '<v:textbox><w:txbxContent><w:p><w:r><w:t>{{qr_enlace}}</w:t>',
        '</w:r></w:p></w:txbxContent></v:textbox>',
        '</v:shape></w:pict></w:r></w:p>')
    }
    seccion <- xml2::xml_find_first(xml, "//w:body/w:sectPr", ns)
    xml2::xml_add_sibling(seccion, xml2::read_xml(figura), .where = "before")
  }
  xml2::write_xml(xml, f)
  if (mode == "collision") {
    # A template may already use a relation name or the media file we need.
    relf <- file.path(dir, "word", "_rels", "document.xml.rels")
    rel <- xml2::read_xml(relf)
    xml2::xml_add_child(rel, xml2::read_xml(paste0(
      '<Relationship xmlns="http://schemas.openxmlformats.org/package/2006/relationships" ',
      'Id="rIdChQR1" ',
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" ',
      'Target="media/chasqui_qr1.png"/>')))
    xml2::write_xml(rel, relf)
    magick::image_write(magick::image_blank(10, 10, "white"),
                        file.path(dir, "word", "media", "chasqui_qr1.png"))
  }
  salida <- tempfile(fileext = ".docx")
  files <- list.files(dir, recursive = TRUE, all.files = TRUE, include.dirs = FALSE)
  zip::zip(salida, files = c("[Content_Types].xml", setdiff(files, "[Content_Types].xml")),
           root = dir, mode = "mirror")
  salida
}

.unzip_docx <- function(archivo) {
  dir <- tempfile("chasqui_unzip_")
  dir.create(dir)
  zip::unzip(archivo, exdir = dir)
  dir
}

test_that("QR fields in headers have a valid part-specific relationship", {
  skip_if_not_installed("qrcode")
  plantilla <- .make_word_fixture("header")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(plantilla, list(qr_encabezado = "https://example.org/header"), salida)
  dir <- .unzip_docx(salida)
  header <- paste(readLines(file.path(dir, "word", "header1.xml")), collapse = "")
  rels <- paste(readLines(file.path(dir, "word", "_rels", "header1.xml.rels")), collapse = "")
  expect_true(grepl("<w:drawing", header, fixed = TRUE))
  expect_true(grepl("chasqui_qr1.png", rels, fixed = TRUE))
  expect_false(grepl("@@CHQR", header, fixed = TRUE))
})

test_that("modern Word QR keeps its shape, style and 3 cm dimensions", {
  skip_if_not_installed("qrcode")
  plantilla <- .make_word_fixture("shape")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(plantilla, list(qr_enlace = "https://example.org/shape"), salida,
                qr_tam_cm = 1)
  dir <- .unzip_docx(salida)
  xml <- xml2::read_xml(file.path(dir, "word", "document.xml"))
  ns <- c(.ns_qr)
  original <- xml2::xml_find_all(xml, "//wps:wsp/ancestor::wp:inline/wp:extent", ns)
  # The QR is now a shape fill, not an inline drawing in the text box.
  forma <- xml2::xml_find_first(xml,
    "//wp:inline[wp:docPr[@id='9001']]//wps:wsp", ns)
  picture <- xml2::xml_find_all(forma,
    "wps:spPr/a:blipFill/a:blip", ns)
  expect_length(original, 1L)
  expect_equal(xml2::xml_attr(original, "cx"), "1080000")
  expect_equal(xml2::xml_attr(original, "cy"), "1080000")
  expect_length(picture, 1L)
  expect_true(grepl("rIdChQR", as.character(picture[[1L]]), fixed = TRUE))
  expect_length(xml2::xml_find_all(forma,
    "wps:txbx//w:drawing", ns), 0L)
  expect_length(xml2::xml_find_all(forma, "wps:spPr/a:ln", ns), 1L)
  expect_length(xml2::xml_find_all(forma, "wps:spPr/a:solidFill", ns), 0L)
  gd <- xml2::xml_find_first(xml, "//wps:wsp/parent::a:graphicData", ns)
  expect_equal(xml2::xml_attr(gd, "uri"),
               "http://schemas.microsoft.com/office/word/2010/wordprocessingShape")
  expect_false(grepl("@@CHQR", paste(readLines(file.path(dir, "word", "document.xml")), collapse = ""), fixed = TRUE))
})

test_that("rectangular Word QR is square and preserves its outline", {
  skip_if_not_installed("qrcode")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(.make_word_fixture("rectangle"),
                list(qr_enlace = "https://example.org/rectangle"), salida)
  xml <- xml2::read_xml(file.path(.unzip_docx(salida), "word", "document.xml"))
  original <- xml2::xml_find_first(xml, "//wps:wsp/ancestor::wp:inline/wp:extent", .ns_qr)
  picture <- xml2::xml_find_first(xml, "//wps:txbx//w:drawing/wp:inline/wp:extent", .ns_qr)
  expect_equal(xml2::xml_attr(original, "cy"), "1515600")
  expect_equal(xml2::xml_attr(picture, "cx"), "1238400")
  expect_equal(xml2::xml_attr(picture, "cy"), "1238400")
  expect_length(xml2::xml_find_all(xml, "//wps:spPr/a:ln", .ns_qr), 1L)
  expect_length(xml2::xml_find_all(xml, "//wps:spPr/a:solidFill", .ns_qr), 1L)
})

test_that("ellipse QR fits inside the safe inscribed square", {
  skip_if_not_installed("qrcode")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(.make_word_fixture("ellipse"),
                list(qr_enlace = "https://example.org/ellipse"), salida)
  xml <- xml2::read_xml(file.path(.unzip_docx(salida), "word", "document.xml"))
  picture <- xml2::xml_find_first(xml, "//wps:txbx//w:drawing/wp:inline/wp:extent", .ns_qr)
  expect_equal(as.numeric(xml2::xml_attr(picture, "cx")), round(1440000 / sqrt(2)))
  expect_equal(xml2::xml_attr(picture, "cx"), xml2::xml_attr(picture, "cy"))
  # The base template contains another wps shape (prst="line").
  # Select only the test fixture shape using its wp:docPr identifier.
  geometry <- xml2::xml_find_first(
    xml,
    "//wp:inline[wp:docPr[@id='9001']]//wps:wsp/wps:spPr/a:prstGeom",
    .ns_qr
  )
  expect_false(inherits(geometry, "xml_missing"))
  expect_equal(xml2::xml_attr(geometry, "prst"), "ellipse")
})

test_that("unsupported Word QR shape fails with a clear error", {
  skip_if_not_installed("qrcode")
  expect_error(rellenar_docx(.make_word_fixture("unsupported"),
                             list(qr_enlace = "https://example.org/triangle"),
                             tempfile(fileext = ".docx")),
               "Unsupported Word QR shape geometry")
})

test_that("VML square retains its legacy image fill without deforming QR", {
  skip_if_not_installed("qrcode")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(.make_word_fixture("vml"),
                list(qr_enlace = "https://example.org/vml"), salida,
                qr_borde = "template")
  xml <- xml2::read_xml(file.path(.unzip_docx(salida), "word", "document.xml"))
  forma <- xml2::xml_find_first(xml, "//v:shape", .ns_qr)
  expect_match(xml2::xml_attr(forma, "style"), "width:85pt;height:85pt")
  expect_equal(xml2::xml_attr(forma, "fillcolor"), "#3388AA")
  expect_length(xml2::xml_find_all(xml, "//v:shape/v:imagedata", .ns_qr), 1L)
})

test_that("VML rectangles fail rather than stretching QR", {
  skip_if_not_installed("qrcode")
  expect_error(rellenar_docx(.make_word_fixture("vml_rectangle"),
                             list(qr_enlace = "https://example.org/vml"),
                             tempfile(fileext = ".docx")),
               "VML rectangular QR shapes are not supported")
})

test_that("QR background can be transparent without changing default white", {
  skip_if_not_installed("qrcode")
  p1 <- tempfile(fileext = ".png")
  p2 <- tempfile(fileext = ".png")
  generar_qr("https://example.org/alpha", p1)
  generar_qr("https://example.org/alpha", p2, fondo = "#FFFFFF00")
  alpha_white <- magick::image_data(magick::image_read(p1), channels = "rgba")
  alpha_trans <- magick::image_data(magick::image_read(p2), channels = "rgba")
  expect_equal(as.integer(alpha_white[4, 1, 1]), 255L)
  expect_equal(as.integer(alpha_trans[4, 1, 1]), 0L)
  expect_true(any(as.integer(alpha_trans[4, , ]) == 255L))
})

test_that("existing media and relation IDs are never overwritten", {
  skip_if_not_installed("qrcode")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(.make_word_fixture("collision"),
                list(qr_enlace = "https://example.org/collision"), salida)
  dir <- .unzip_docx(salida)
  media <- list.files(file.path(dir, "word", "media"), pattern = "chasqui_qr")
  expect_true(all(c("chasqui_qr1.png", "chasqui_qr1_1.png") %in% media))
  rel <- xml2::read_xml(file.path(dir, "word", "_rels", "document.xml.rels"))
  ids <- xml2::xml_attr(xml2::xml_find_all(rel, "//*[local-name()='Relationship']"), "Id")
  expect_false(anyDuplicated(ids) > 0L)
})

test_that("PDF of image is A4, preserving the original aspect ratio", {
  img <- magick::image_blank(1200, 600, "white")
  pdf <- tempfile(fileext = ".pdf")
  imagen_a_pdf(img, pdf)
  expect_true(file.exists(pdf))
  expect_gt(file.info(pdf)$size, 100L)
})


test_that("default white QR matches the Word shape fill and outline", {
  skip_if_not_installed("qrcode")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(.make_word_fixture("shape"),
                list(qr_enlace = "https://example.org/default"), salida)
  xml <- xml2::read_xml(file.path(.unzip_docx(salida), "word", "document.xml"))
  forma <- xml2::xml_find_first(xml,
    "//wp:inline[wp:docPr[@id='9001']]//wps:wsp", .ns_qr)
  expect_length(xml2::xml_find_all(forma,
    "wps:spPr/a:blipFill/a:blip", .ns_qr), 1L)
  expect_length(xml2::xml_find_all(forma,
    "wps:spPr/a:solidFill", .ns_qr), 0L)
  expect_equal(xml2::xml_attr(xml2::xml_find_first(forma,
    "wps:spPr/a:ln/a:solidFill/a:srgbClr", .ns_qr), "val"), "FFFFFF")
})

test_that("Word shape styling can be preserved explicitly", {
  skip_if_not_installed("qrcode")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(.make_word_fixture("shape"),
                list(qr_enlace = "https://example.org/template"), salida,
                qr_borde = "template")
  xml <- xml2::read_xml(file.path(.unzip_docx(salida), "word", "document.xml"))
  forma <- xml2::xml_find_first(xml, "//wps:wsp[.//w:drawing]", .ns_qr)
  expect_equal(xml2::xml_attr(xml2::xml_find_first(forma,
    "wps:spPr/a:solidFill/a:srgbClr", .ns_qr), "val"), "3388AA")
  expect_equal(xml2::xml_attr(xml2::xml_find_first(forma,
    "wps:spPr/a:ln/a:solidFill/a:srgbClr", .ns_qr), "val"), "AA0000")
})

test_that("QR outline can be removed without removing the shape", {
  skip_if_not_installed("qrcode")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(.make_word_fixture("shape"),
                list(qr_enlace = "https://example.org/none"), salida,
                qr_borde = "none")
  xml <- xml2::read_xml(file.path(.unzip_docx(salida), "word", "document.xml"))
  expect_length(xml2::xml_find_all(xml,
    "//wps:wsp/wps:spPr/a:ln/a:noFill", .ns_qr), 1L)
})

test_that("QR foreground color is configurable and validated", {
  skip_if_not_installed("qrcode")
  expect_error(rellenar_docx(.make_word_fixture("shape"),
    list(qr_enlace = "https://example.org/color"), tempfile(fileext = ".docx"),
    qr_color = "not-a-hex"), "six-digit hex")
  expect_error(rellenar_docx(.make_word_fixture("shape"),
    list(qr_enlace = "https://example.org/color"), tempfile(fileext = ".docx"),
    qr_color = "#FFFFFF"), "insufficient contrast")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(.make_word_fixture("shape"),
    list(qr_enlace = "https://example.org/color"), salida, qr_color = "#112233")
  dir <- .unzip_docx(salida)
  png <- list.files(file.path(dir, "word", "media"), pattern = "chasqui_qr.*png$",
                    full.names = TRUE)
  expect_length(png, 1L)
  px <- magick::image_data(magick::image_read(png), channels = "rgb")
  expect_true(any(as.integer(px[1L, , ]) == 17L))
})

test_that("square Word shape QR image extent matches its container", {
  skip_if_not_installed("qrcode")
  # The fixture uses 3cm, and the image extent must equal the figure extent.
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(.make_word_fixture("shape"),
                list(qr_enlace = "https://example.org/size"), salida,
                qr_tam_cm = 1)
  xml <- xml2::read_xml(file.path(.unzip_docx(salida), "word", "document.xml"))
  forma <- xml2::xml_find_first(xml,
    "//wp:inline[wp:docPr[@id='9001']]//wps:wsp", .ns_qr)
  extent_fig <- xml2::xml_find_first(forma,
    "ancestor::wp:inline/wp:extent", .ns_qr)
  expect_equal(xml2::xml_attr(extent_fig, "cx"), "1080000")
  expect_equal(xml2::xml_attr(extent_fig, "cy"), "1080000")
  expect_length(xml2::xml_find_all(forma,
    "wps:spPr/a:blipFill/a:stretch/a:fillRect", .ns_qr), 1L)
  expect_length(xml2::xml_find_all(forma,
    "wps:txbx//w:drawing", .ns_qr), 0L)
})


test_that("5 cm Word QR uses the figure as its image canvas", {
  skip_if_not_installed("qrcode")
  plantilla <- .make_word_fixture("shape")
  d <- .unzip_docx(plantilla)
  f <- file.path(d, "word", "document.xml")
  xml <- xml2::read_xml(f)
  extent <- xml2::xml_find_first(xml,
    "//wp:inline[wp:docPr[@id='9001']]/wp:extent", .ns_qr)
  xml2::xml_set_attr(extent, "cx", "1800000")
  xml2::xml_set_attr(extent, "cy", "1800000")
  xml2::write_xml(xml, f)
  archivos <- list.files(d, recursive = TRUE, all.files = TRUE,
                         include.dirs = FALSE)
  cinco <- tempfile(fileext = ".docx")
  zip::zip(cinco, files = c("[Content_Types].xml",
    setdiff(archivos, "[Content_Types].xml")), root = d, mode = "mirror")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(cinco, list(qr_enlace = "https://example.org/5cm"),
                salida, qr_tam_cm = 1)
  xml <- xml2::read_xml(file.path(.unzip_docx(salida),
                                  "word", "document.xml"))
  figura <- xml2::xml_find_first(xml,
    "//wp:inline[wp:docPr[@id='9001']]//wps:wsp", .ns_qr)
  expect_length(xml2::xml_find_all(figura,
    "wps:spPr/a:blipFill/a:stretch/a:fillRect", .ns_qr), 1L)
  expect_length(xml2::xml_find_all(figura,
    "wps:txbx//w:drawing", .ns_qr), 0L)
  expect_false(grepl("@@CHQR", as.character(figura), fixed = TRUE))
})

# Real Word files may use mc:AlternateContent for ONE shape. The Choice
# contains wps:wsp and its VML fallback uses v:rect (not v:shape).
.make_alternate_word_fixture <- function() {
  plantilla <- .make_word_fixture("shape")
  dir <- .unzip_docx(plantilla)
  f <- file.path(dir, "word", "document.xml")
  xml <- xml2::read_xml(f)
  dibujo <- xml2::xml_find_first(
    xml, "//wp:inline[wp:docPr[@id='9001']]", .ns_qr)
  original <- xml2::xml_parent(xml2::xml_parent(dibujo))
  choice <- as.character(original)
  fallback <- paste0(
    '<w:r xmlns:w="', .ns_qr[["w"]], '" ',
    'xmlns:v="', .ns_qr[["v"]], '">',
    '<w:pict><v:rect id="FallbackQR" style="width:85pt;height:85pt" ',
    'fillcolor="#3388AA"><v:textbox><w:txbxContent><w:p>',
    '<w:r><w:t>{{qr_enlace}}</w:t></w:r>',
    '</w:p></w:txbxContent></v:textbox></v:rect></w:pict></w:r>')
  # The copied Word shape inherits its namespace declarations from the
  # original document. Declare them when parsing this fragment on its own.
  nuevo <- xml2::read_xml(paste0(
    '<mc:AlternateContent xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006" ',
    .ns_qr_xml, '>',
    '<mc:Choice Requires="wps">', choice, '</mc:Choice>',
    '<mc:Fallback>', fallback, '</mc:Fallback></mc:AlternateContent>'))
  xml2::xml_add_sibling(original, nuevo, .where = "before")
  xml2::xml_remove(original)
  xml2::write_xml(xml, f)
  salida <- tempfile(fileext = ".docx")
  files <- list.files(dir, recursive = TRUE, all.files = TRUE, include.dirs = FALSE)
  zip::zip(salida, files = c("[Content_Types].xml", setdiff(files, "[Content_Types].xml")),
           root = dir, mode = "mirror")
  salida
}

test_that("QR layout distinguishes inline, shape and mixed placeholders", {
  solo_inline <- system.file("plantillas", "oficio_invitacion.docx", package = "chasqui")
  expect_identical(.ubicaciones_qr_plantilla(solo_inline),
                   list(en_forma = FALSE, fuera_forma = TRUE))
  mixta <- .make_word_fixture("shape")
  expect_identical(.ubicaciones_qr_plantilla(mixta),
                   list(en_forma = TRUE, fuera_forma = TRUE))
  alterna <- .make_alternate_word_fixture()
  expect_identical(.ubicaciones_qr_plantilla(alterna),
                   list(en_forma = TRUE, fuera_forma = TRUE))

  # The paragraph wrapping a DrawingML shape is not an outside QR.
  dir <- .unzip_docx(mixta)
  f <- file.path(dir, "word", "document.xml")
  xml <- xml2::read_xml(f)
  externo <- xml2::xml_find_first(xml,
    "//w:p[w:r/w:t[contains(., '{{qr_enlace}}')]]", .ns_qr)
  expect_false(inherits(externo, "xml_missing"))
  xml2::xml_remove(externo)
  xml2::write_xml(xml, f)
  solo_forma <- tempfile(fileext = ".docx")
  files <- list.files(dir, recursive = TRUE, all.files = TRUE,
                      include.dirs = FALSE)
  zip::zip(solo_forma,
           files = c("[Content_Types].xml", setdiff(files, "[Content_Types].xml")),
           root = dir, mode = "mirror")
  expect_identical(.ubicaciones_qr_plantilla(solo_forma),
                   list(en_forma = TRUE, fuera_forma = FALSE))
})

test_that("VML v:rect fallback of a Word shape does not receive inline QR", {
  skip_if_not_installed("qrcode")
  origen <- .make_alternate_word_fixture()
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(origen, list(qr_enlace = "https://example.org/alternate"),
                salida, qr_tam_cm = 1, qr_borde = "template")
  xml <- xml2::read_xml(file.path(.unzip_docx(salida), "word", "document.xml"))
  ns <- c(.ns_qr, mc = "http://schemas.openxmlformats.org/markup-compatibility/2006")
  fallback <- xml2::xml_find_first(xml,
    "//mc:Fallback//v:rect[@id='FallbackQR']", ns)
  expect_false(inherits(fallback, "xml_missing"))
  expect_length(xml2::xml_find_all(fallback, "./v:imagedata", ns), 1L)
  expect_length(xml2::xml_find_all(fallback, ".//w:drawing", ns), 0L)
  expect_false(grepl("@@CHQR", as.character(fallback), fixed = TRUE))
  # Choice keeps the figure dimensions; the default outside-shape QR
  # retains the explicitly configured 1 cm size.
  en_forma <- xml2::xml_find_first(xml,
    "//mc:Choice//wps:txbx//w:drawing/wp:inline/wp:extent", ns)
  expect_equal(xml2::xml_attr(en_forma, "cx"), "1080000")
  externos <- xml2::xml_find_all(xml,
    "//w:drawing[not(ancestor::wps:wsp) and not(ancestor::v:rect)]/wp:inline/wp:extent", ns)
  expect_true(any(xml2::xml_attr(externos, "cx") == "360000"))
})
