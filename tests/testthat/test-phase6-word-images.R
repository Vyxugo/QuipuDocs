# Phase 6: local/URL/Excel-image resources and OOXML placement; network-free.

.phase6_template <- function() testthat::test_path("fixtures", "phase6_word_images.docx")

.phase6_photo <- function() {
  f <- tempfile(fileext = ".png")
  img <- magick::image_blank(width = 160, height = 80, color = "#2277AA")
  magick::image_write(img, f, format = "png")
  f
}

.phase6_contents <- function(docx) {
  d <- tempfile("phase6_inspect_")
  dir.create(d)
  on.exit(unlink(d, recursive = TRUE), add = TRUE)
  zip::unzip(docx, exdir = d)
  xml <- xml2::read_xml(file.path(d, "word", "document.xml"))
  footer <- xml2::read_xml(file.path(d, "word", "footer1.xml"))
  rel <- xml2::read_xml(file.path(d, "word", "_rels", "document.xml.rels"))
  f_rel <- xml2::read_xml(file.path(d, "word", "_rels", "footer1.xml.rels"))
  list(xml = xml, footer = footer, rel = rel, footer_rel = f_rel,
       media = list.files(file.path(d, "word", "media")))
}

test_that("Word images render inline and into modern shapes without replacing QR", {
  skip_if_not_installed("magick")
  photo <- .phase6_photo()
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(.phase6_template(),
    list(nombre = "Ana", foto = photo, rect = photo, oval = photo,
         rounded = photo, footer_photo = photo,
         qr_link = "https://example.org/record"), salida,
    render_as = c(foto = "image", rect = "image", oval = "image",
                  rounded = "image", footer_photo = "image", qr_link = "qr"),
    image_width_cm = 5, image_height_cm = 4,
    image_options = list(foto = list(fit = "fit"),
                         rect = list(fit = "fill"),
                         oval = list(fit = "fill")))
  expect_true(file.exists(salida))
  o <- .phase6_contents(salida)
  tx <- as.character(o$xml)
  expect_false(grepl("@@CHIM|@@CHQR|\\{\\{foto\\}\\}", tx))
  expect_true(grepl("Ana", tx, fixed = TRUE))
  expect_true(any(grepl("^chasqui_img_.*\\.png$", o$media)))
  expect_true(any(grepl("^chasqui_qr.*\\.png$", o$media)))
  expect_equal(length(xml2::xml_find_all(o$xml,
    "//*[local-name()='blipFill' and parent::*[local-name()='spPr']]")), 3L)
  expect_equal(length(xml2::xml_find_all(o$rel,
    "//*[local-name()='Relationship' and contains(@Id,'rIdChIM')]")), 4L)
  expect_equal(length(xml2::xml_find_all(o$footer_rel,
    "//*[local-name()='Relationship' and contains(@Id,'rIdChIM')]")), 1L)
  expect_true(grepl("Chasqui image", as.character(o$footer), fixed = TRUE))
  expect_true(grepl("wp:inline", tx, fixed = TRUE))
})

test_that("Missing or unsupported images never produce a partial Word file", {
  sin <- tempfile(fileext = ".docx")
  expect_error(rellenar_docx(.phase6_template(),
    list(nombre = "Ana", foto = "no-file-here.png"), sin,
    render_as = c(foto = "image")), "Image \\{\\{foto\\}\\}")
  expect_false(file.exists(sin))
  no_https <- tempfile(fileext = ".docx")
  expect_error(rellenar_docx(.phase6_template(),
    list(foto = "http://example.org/img.png"), no_https,
    render_as = c(foto = "image")), "public HTTPS")
  expect_false(file.exists(no_https))
  expect_error(.ruta_imagen_word("/tmp/secret.png", NULL, NULL,
                                  allow_local_images = FALSE), "Only HTTPS")
  f <- tempfile(fileext = ".png")
  writeLines("not an image", f)
  expect_error(rellenar_docx(.phase6_template(), list(foto = f),
    tempfile(fileext = ".docx"), render_as = c(foto = "image")),
    "Unsupported image bytes")
})

test_that("Image framing is validated and quick view hides sensitive URLs", {
  expect_identical(.opciones_imagen_word(list(foto = list(fit = "fill")), "foto"), "fill")
  expect_identical(.opciones_imagen_word(NULL, "foto"), "fit")
  expect_error(.opciones_imagen_word(list(foto = "distort"), "foto"), "Invalid image")
  expect_error(.validar_dim_word(0.1, "width"), "between")
  html <- vista_html_docx(.phase6_template(),
    list(foto = "https://example.org/photo.png?private=secret"),
    render_as = c(foto = "image"))
  expect_true(grepl("[Image]", html, fixed = TRUE))
  expect_false(grepl("private=secret", html, fixed = TRUE))
})

test_that("quick preview handles unmapped template fields", {
  # Most templates have more placeholders than the selected row contains.
  # An explicitly configured missing Image field must not crash the preview.
  html <- vista_html_docx(.phase6_template(), list(nombre = "Ana"),
    render_as = c(foto = "image", qr_link = "qr"))
  expect_true(grepl("Ana", html, fixed = TRUE))
  expect_true(grepl("[Image]", html, fixed = TRUE))
  expect_true(grepl("[rect]", html, fixed = TRUE))
  expect_true(grepl("[oval]", html, fixed = TRUE))
  # A preview with all fields absent also needs to stay usable.
  empty <- vista_html_docx(.phase6_template(), list())
  expect_true(grepl('class="vacio"', empty, fixed = TRUE))
})

test_that("one source can be independently mapped as Text, QR and Image", {
  f <- .phase6_photo()
  d <- data.frame(src = f, stringsAsFactors = FALSE)
  m <- list(foto = list(origen = "columna", valor = "src", render_as = "image"),
            nombre = list(origen = "columna", valor = "src", render_as = "text"))
  mapped <- mapear_datos(d, c("foto", "nombre"), m)
  expect_identical(mapped$foto, mapped$nombre)
  expect_identical(.tipos_render_campos(c("foto", "nombre"),
    c(foto = "image", nombre = "text")), c(foto = "image", nombre = "text"))
})

test_that("Excel in-cell image provenance survives row selection and mapping", {
  libro <- tempfile(fileext = ".xlsx")
  writeLines("placeholder", libro)
  datos <- data.frame(nombre = c("Ana", "Luis", "Carmen"),
                      foto = c(NA_character_, NA_character_, NA_character_))
  refs <- data.frame(column = 2L, data_row = 2L, status = "available",
                     media_part = "xl/media/image3.png", stringsAsFactors = FALSE)
  attr(datos, "chasqui_embedded_images") <- refs
  attr(datos, "chasqui_excel_file") <- libro
  d <- .filtrar_datos_imagenes(datos, c(3L, 2L))
  expect_identical(attr(d, "chasqui_embedded_images")$data_row, 2L)
  # The selected source row is 2nd in the subset; its image belongs to {{imagen}}.
  m <- list(imagen = list(origen = "columna", valor = "foto"),
            nombre = list(origen = "columna", valor = "nombre"))
  final <- mapear_datos(d, c("imagen", "nombre"), m)
  r <- attr(final, "chasqui_image_refs")
  expect_equal(nrow(r), 1L)
  expect_identical(r$field[[1L]], "imagen")
  expect_identical(r$data_row[[1L]], 2L)
  row <- valores_fila(final, 2L)
  expect_identical(attr(row, "chasqui_image_refs")$imagen$media_part,
                   "xl/media/image3.png")
  expect_identical(attr(row, "chasqui_image_refs")$imagen$xlsx_file, libro)
  expect_null(attr(valores_fila(final, 1L), "chasqui_image_refs"))
})

test_that("mixed valid and invalid image rows are reported individually", {
  foto <- .phase6_photo()
  datos <- data.frame(nombre = c("Ana", "Luis"),
                      foto = c(foto, "missing-image.png"), stringsAsFactors = FALSE)
  out <- generar_lote(datos, .phase6_template(), dir_salida = tempfile("phase6_lot_"),
    formatos = "docx", patron_nombre = "{{n}}_record",
    render_as = c(foto = "image"), image_width_cm = 4, image_height_cm = 3)
  expect_equal(length(out$archivos), 1L)
  expect_equal(nrow(out$errores), 1L)
  expect_equal(out$errores$fila[[1]], 2L)
  expect_true(file.exists(out$archivos[[1L]]))
})
