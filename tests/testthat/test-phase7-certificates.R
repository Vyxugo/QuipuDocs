# Phase 7: image-template composition must not affect the Word engine or the
# layout and QR semantics of older certificate designs.

.f7_background <- function(width = 600L, height = 400L) {
  f <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(width, height, "white"), f)
  f
}

.f7_photo <- function() {
  f <- tempfile(fileext = ".png")
  left <- magick::image_blank(100, 100, "#ff0000")
  right <- magick::image_blank(100, 100, "#0000ff")
  img <- magick::image_append(c(left, right))
  magick::image_write(img, f)
  f
}

.f7_bytes <- function(img) as.integer(magick::image_data(img, channels = "rgba"))

.f7_element <- function(source, image_width = 20, image_height = 30, ...)
  diseno_imagen(source, x = 50, y = 50, tipo = "imagen",
    image_width = image_width, image_height = image_height, ...)

test_that("old design JSON and legacy QR sizes are compatible", {
  old <- system.file("plantillas", "certificado_diseno.json", package = "chasqui")
  els <- leer_diseno(old)
  expect_true(length(els) >= 11)
  expect_identical(els[[11]]$tipo, "qr")
  expect_equal(as.numeric(els[[11]]$tam), 95) # JSON scalar remains unchanged
  expect_identical(els[[11]]$qr_fondo, "white")
  expect_true(all(vapply(els, function(e) e$tipo %in% c("texto", "qr"), logical(1))))
  tmp <- tempfile(fileext = ".json")
  guardar_diseno(els, tmp)
  expect_equal(leer_diseno(tmp), els)
})

test_that("Image dimensions and fit validate before a design is stored", {
  e <- .f7_element("{{foto}}", image_fit = "fill")
  expect_identical(e$image_fit, "fill")
  expect_identical(e$tipo, "imagen")
  expect_error(diseno_imagen("{{foto}}", tipo = "imagen", image_width = 0),
    "dimensions")
  expect_error(diseno_imagen("{{foto}}", tipo = "imagen", image_height = 101),
    "dimensions")
  expect_error(diseno_imagen("{{foto}}", tipo = "imagen", image_fit = "stretch"))
  expect_error(diseno_imagen("{{qr}}", tipo = "qr", qr_fondo = "opaque"))
})

test_that("Image elements roundtrip JSON with independent configurations", {
  els <- list(.f7_element("{{imagen}}"),
              .f7_element("{{imagen}}", image_fit = "fill", image_width = 12),
              diseno_imagen("{{enlace}}", tipo = "qr", qr_fondo = "transparent"))
  path <- tempfile(fileext = ".json")
  guardar_diseno(els, path, "fondo.png")
  restored <- leer_diseno(path)
  expect_equal(restored, els)
  expect_equal(restored[[2L]]$image_width, 12)
  expect_identical(restored[[3L]]$qr_fondo, "transparent")
})

test_that("Fit and Fill preserve aspect ratio and affect only the picture box", {
  fondo <- .f7_background()
  foto <- .f7_photo()
  el <- .f7_element("{{foto}}")
  fit <- renderizar_imagen(fondo, list(el), list(foto = foto))
  el$image_fit <- "fill"
  fill <- renderizar_imagen(fondo, list(el), list(foto = foto))
  expect_equal(unname(unlist(magick::image_info(fit)[c("width", "height")])), c(600,400))
  expect_equal(unname(unlist(magick::image_info(fill)[c("width", "height")])), c(600,400))
  expect_false(identical(.f7_bytes(fit), .f7_bytes(fill)))
  expect_identical(.f7_bytes(magick::image_crop(fit, "10x10+0+0")),
                   .f7_bytes(magick::image_crop(fill, "10x10+0+0")))
})

test_that("Preview scales the same picture proportions as the export", {
  fondo <- .f7_background(800L, 400L)
  foto <- .f7_photo()
  el <- .f7_element("{{foto}}", image_fit = "fill")
  full <- renderizar_imagen(fondo, list(el), list(foto = foto))
  small <- renderizar_imagen(fondo, list(el), list(foto = foto), ancho_salida = 400)
  expect_equal(magick::image_info(full)$width, 800)
  expect_equal(magick::image_info(small)$width, 400)
  expect_equal(magick::image_info(small)$height, 200)
})

test_that("QR background is configurable while default relative size is unchanged", {
  skip_if_not_installed("qrcode")
  fondo <- .f7_background()
  legacy <- diseno_imagen("{{enlace}}", x = 50, y = 50, tam = 110, tipo = "qr")
  white <- renderizar_imagen(fondo, list(legacy), list(enlace = "https://example.org/1"))
  trans <- legacy
  trans$qr_fondo <- "transparent"
  clear <- renderizar_imagen(fondo, list(trans), list(enlace = "https://example.org/1"))
  other <- renderizar_imagen(fondo, list(legacy), list(enlace = "https://example.org/2"))
  expect_false(identical(.f7_bytes(white), .f7_bytes(other)))
  expect_equal(magick::image_info(white)$width, 600)
  expect_equal(magick::image_info(clear)$width, 600)
  qr <- generar_qr("https://example.org/1", tam = 66)
  expect_equal(magick::image_info(qr)$width, round(legacy$tam * 600 / 1000))
})

test_that("Unassigned QR or Image never encodes a literal placeholder", {
  fondo <- .f7_background()
  els <- list(diseno_imagen("{{enlace}}", tipo = "qr"),
              .f7_element("{{foto}}"))
  blank <- magick::image_read(fondo)
  exported <- renderizar_imagen(fondo, els,
    list(enlace = "", foto = ""))
  expect_identical(.f7_bytes(exported), .f7_bytes(blank))
  preview <- renderizar_imagen(fondo, els, list(enlace = "", foto = ""),
    preview = TRUE)
  expect_false(identical(.f7_bytes(preview), .f7_bytes(blank)))
})

test_that("Local pictures work in the API but are blocked in hosted Shiny", {
  fondo <- .f7_background()
  foto <- .f7_photo()
  element <- .f7_element("{{foto}}")
  expect_s3_class(renderizar_imagen(fondo, list(element), list(foto = foto)),
                  "magick-image")
  expect_error(renderizar_imagen(fondo, list(element), list(foto = foto),
    allow_local_images = FALSE), "Only HTTPS")
  expect_error(renderizar_imagen(fondo,
    list(.f7_element("bad: {{foto}}")), list(foto = foto)), "single")
  expect_error(renderizar_imagen(fondo,
    list(.f7_element("{{foto}} + {{otra}}")), list(foto = foto, otra = foto)),
    "single")
})

test_that("Certificate batch creates a separate PNG and PDF per row", {
  fondo <- .f7_background()
  f1 <- .f7_photo()
  f2 <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(200, 100, "#00ff00"), f2)
  els <- list(.f7_element("{{foto}}"),
    diseno_imagen("{{enlace}}", x = 20, y = 20, tipo = "qr", tam = 60))
  tabla <- data.frame(foto = c(f1, f2), enlace = c("https://example.org/1",
    "https://example.org/2"))
  dir <- tempfile("f7_batch_")
  res <- generar_lote(tabla, fondo, dir_salida = dir, elementos = els,
    formatos = c("png", "pdf"), patron_nombre = "{{n}}", comprimir = TRUE)
  on.exit(unlink(c(dir, paste0(dir, ".zip")), recursive = TRUE), add = TRUE)
  expect_equal(nrow(res$errores), 0L)
  expect_length(res$archivos, 4L)
  expect_true(all(file.exists(res$archivos)))
  expect_true(file.exists(res$zip))
  pngs <- res$archivos[grepl("\\.png$", res$archivos)]
  expect_length(pngs, 2L)
  expect_false(identical(.f7_bytes(magick::image_read(pngs[[1L]])),
                         .f7_bytes(magick::image_read(pngs[[2L]]))))
})

test_that("An invalid picture reports a row error without reusing another row", {
  fondo <- .f7_background()
  foto <- .f7_photo()
  data <- data.frame(foto = c(foto, "C:/does-not-exist/foto.png"))
  dir <- tempfile("f7_fail_")
  res <- generar_lote(data, fondo, dir_salida = dir, formatos = "png",
    patron_nombre = "{{n}}", elementos = list(.f7_element("{{foto}}")))
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  expect_length(res$archivos, 1L)
  expect_equal(res$errores$fila, 2L)
  expect_false(file.exists(file.path(dir, "Imagen", "2.png")))
})

test_that("Excel embedded images are propagated to mapped certificate fields", {
  # Use a generated workbook with real in-cell image relationships.
  libro <- .phase4_fixture()
  on.exit(unlink(libro), add = TRUE)
  d <- leer_datos(libro, hoja = "oficios")
  refs <- attr(d, "chasqui_embedded_images")
  expect_true(is.data.frame(refs) && nrow(refs) > 0L)
  expect_true("imagen" %in% names(d))
  m <- list(foto = list(origen = "columna", valor = "imagen"))
  d2 <- mapear_datos(d, "foto", m)
  i <- which(attr(d2, "chasqui_image_refs")$field == "foto")[[1L]]
  row <- attr(d2, "chasqui_image_refs")$data_row[[i]]
  v <- valores_fila(d2, row)
  expect_true(is.list(attr(v, "chasqui_image_refs")$foto))
  fondo <- .f7_background()
  img <- renderizar_imagen(fondo, list(.f7_element("{{foto}}")), v)
  expect_s3_class(img, "magick-image")
  # In-cell images have no text: rendering must nevertheless use the OOXML ref.
  expect_false(identical(.f7_bytes(img),
    .f7_bytes(magick::image_read(fondo))))
})

test_that("A normalized image resource can be rendered directly", {
  foto <- .f7_photo()
  r <- list(status = "ok", local_path = foto)
  img <- renderizar_imagen(.f7_background(),
    list(.f7_element("{{foto}}")), list(foto = r))
  expect_s3_class(img, "magick-image")
})

test_that("Direct certificate batch infers embedded refs from matching columns", {
  libro <- .phase4_fixture()
  on.exit(unlink(libro), add = TRUE)
  d <- .filtrar_datos_imagenes(leer_datos(libro, hoja = "oficios"), 1L)
  destino <- tempfile("f7_embedded_")
  res <- generar_lote(d, .f7_background(), destino,
    elementos = list(.f7_element("{{imagen}}")), formatos = "png",
    patron_nombre = "{{n}}")
  on.exit(unlink(destino, recursive = TRUE), add = TRUE)
  expect_equal(nrow(res$errores), 0L)
  expect_length(res$archivos, 1L)
  expect_true(file.exists(res$archivos[[1L]]))
  # Verify the actual PNG contains an image, not just the white background.
  output <- magick::image_read(res$archivos[[1L]])
  expect_false(identical(.f7_bytes(output),
    .f7_bytes(magick::image_read(.f7_background()))))
})
