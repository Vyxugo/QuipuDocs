# Phase 2 integration: source mapping, render type, Word generation and settings.

.word_phase2 <- function() {
  system.file("plantillas", "oficio_invitacion.docx", package = "chasqui",
              mustWork = TRUE)
}

.docx_xml_text <- function(path) {
  f <- tempfile("phase2_word_")
  dir.create(f)
  on.exit(unlink(f, recursive = TRUE), add = TRUE)
  zip::unzip(path, exdir = f)
  xml <- xml2::read_xml(file.path(f, "word", "document.xml"))
  list(xml = as.character(xml),
       media = list.files(file.path(f, "word", "media"), pattern = "^chasqui_qr"))
}

test_that("bounded source classification does not depend on column names", {
  expect_equal(.detectar_contenido_columna(c(NA, "", "hello")), "text")
  expect_equal(.detectar_contenido_columna(c("https://example.org/path?x=1")), "web_url")
  expect_equal(.detectar_contenido_columna(c("https://example.org/photo.JPEG?size=10")), "image_url")
  expect_equal(.detectar_contenido_columna(c("https://example.org/photo.webp#preview")), "image_url")
  expect_equal(.detectar_contenido_columna(c("https://example.org/a", "hello")), "mixed")
  expect_equal(.detectar_contenido_columna(c(NA_character_, "")), "empty")
  expect_equal(.detectar_contenido_columna(as.Date("2026-10-20")), "date")
  expect_equal(.detectar_contenido_columna(1:1000), "number")
  expect_equal(.detectar_contenido_columna(rep("https://example.org", 200)), "web_url")
  expect_error(.detectar_contenido_columna("x", max_muestra = 0), "Sample size")
})

test_that("render types override legacy qr_ names without changing defaults", {
  tipos <- .tipos_render_campos(c("numero", "qr_enlace"))
  expect_identical(unname(tipos), c("text", "qr"))
  nuevos <- .tipos_render_campos(c("numero", "qr_enlace"),
                                c(numero = "QR code", qr_enlace = "Text"))
  expect_identical(unname(nuevos), c("qr", "text"))
  expect_error(.tipos_render_campos("numero", "qr"), "named")
})

test_that("same URL can be text and QR in separate Word placeholders", {
  skip_if_not_installed("qrcode")
  url <- "https://example.org/phase-2"
  mapa <- list(
    numero = list(origen = "columna", valor = "enlace", render_as = "text"),
    qr_enlace = list(origen = "columna", valor = "enlace", render_as = "qr")
  )
  d <- mapear_datos(data.frame(enlace = url), names(mapa), mapa)
  expect_identical(d$numero, d$qr_enlace)
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(.word_phase2(), valores_fila(d, 1L), salida,
                render_as = c(numero = "text", qr_enlace = "qr"))
  res <- .docx_xml_text(salida)
  expect_true(grepl(url, res$xml, fixed = TRUE))
  expect_true(length(res$media) >= 1L)
  expect_false(grepl("@@CHQR", res$xml, fixed = TRUE))
})

test_that("arbitrary Word field becomes QR and qr_* can become text", {
  skip_if_not_installed("qrcode")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(.word_phase2(),
    list(numero = "https://example.org/number", qr_enlace = "TEXT-QR-FIELD"),
    salida, render_as = c(numero = "qr", qr_enlace = "text"))
  res <- .docx_xml_text(salida)
  expect_true(grepl("TEXT-QR-FIELD", res$xml, fixed = TRUE))
  expect_length(res$media, 1L)
  expect_false(grepl("@@CHQR", res$xml, fixed = TRUE))
})

test_that("Word QR layout uses the configured field, not its name", {
  layout <- .ubicaciones_qr_plantilla(.word_phase2(), campos_qr = "qr_enlace")
  expect_true(layout$fuera_forma)
  other <- .ubicaciones_qr_plantilla(.word_phase2(), campos_qr = "numero")
  expect_true(other$fuera_forma)
  none <- .ubicaciones_qr_plantilla(.word_phase2(), campos_qr = character())
  expect_false(none$en_forma)
  expect_false(none$fuera_forma)
})

test_that("settings preserve render choices and legacy settings remain readable", {
  archivo <- tempfile(fileext = ".json")
  m <- list(codigo = list(origen = "columna", valor = "enlace", render_as = "qr"),
            url = list(origen = "columna", valor = "enlace", render_as = "text"))
  guardar_config(m, archivo = archivo)
  nuevo <- leer_config(archivo)
  expect_identical(nuevo$mapeo$codigo$render_as, "qr")
  expect_identical(nuevo$mapeo$url$render_as, "text")
  legacy <- tempfile(fileext = ".json")
  writeLines('{"version":1,"mapeo":{"qr_enlace":{"origen":"columna","valor":"enlace"}},"elementos":[]}', legacy)
  antiguo <- leer_config(legacy)
  expect_null(antiguo$mapeo$qr_enlace$render_as)
})

test_that("Missing Word Image source is reported instead of silently rendered as text", {
  expect_error(rellenar_docx(.word_phase2(), list(numero = "photo.png"),
                            tempfile(fileext = ".docx"),
                            render_as = c(numero = "image")),
               "Image \\{\\{numero\\}\\}")
})

test_that("quick preview follows the field render choice", {
  html <- vista_html_docx(.word_phase2(),
    list(numero = "https://example.org/preview", qr_enlace = "TEXT-LINK"),
    render_as = c(numero = "qr", qr_enlace = "text"))
  expect_true(grepl("QR:", html, fixed = TRUE))
  expect_true(grepl("TEXT-LINK", html, fixed = TRUE))
})
test_that("quick preview handles missing legacy Word placeholders", {
  html <- vista_html_docx(.word_phase2(), list(numero = "0190"))
  expect_true(grepl("0190", html, fixed = TRUE))
  expect_true(grepl('class="vacio"', html, fixed = TRUE))
})
