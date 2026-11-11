# First UI refinement: direct resize handles must modify box dimensions,
# not the font size, while old certificates keep their historical rendering.
test_that("text box geometry changes independently from font size", {
  el <- diseno_imagen("Un texto de ejemplo", tam = 28, x = 50, y = 45)
  expect_equal(el$ancho, 0)
  expect_equal(el$alto_texto, 0)
  original <- list(el, diseno_imagen("Segundo texto", tam = 12))
  geom <- chasqui:::.studio_geometria(list(kind = "resize", text_width = 36.26,
    text_height = 12.32, x = 60.12, y = 49.75), el)
  expect_equal(geom, list(ancho = 36.5, alto_texto = 12.5, x = 60, y = 50))
  changed <- chasqui:::.actualizar_elemento_diseno(original, el$id, geom)
  expect_equal(changed[[1]]$tam, 28)
  expect_equal(changed[[1]]$ancho, 36.5)
  expect_equal(changed[[1]]$alto_texto, 12.5)
  expect_identical(changed[[2]], original[[2]])
  expect_equal(chasqui:::.studio_objeto(changed[[1]], list())$text_height, 12.5)
})

test_that("image and QR side resizing update only the selected geometry", {
  img <- diseno_imagen("{{photo}}", tipo = "imagen", x = 50, y = 50)
  expect_equal(chasqui:::.studio_geometria(list(kind = "resize", width = 23.3,
    height = 34.6, x = 51.1, y = 47.7), img),
    list(image_width = 23, image_height = 35, x = 51, y = 47.5))
  qr <- diseno_imagen("{{url}}", tipo = "qr", tam = 100)
  expect_equal(chasqui:::.studio_geometria(list(kind = "resize", size = 90.2,
    x = 75.2, y = 80.1), qr), list(tam = 90, x = 75, y = 80))
  expect_null(chasqui:::.studio_geometria(list(kind = "resize", size = 90,
    x = 20), qr))
  expect_null(chasqui:::.studio_geometria(list(kind = "resize", text_width = Inf,
    text_height = 10), diseno_imagen("Text")))
  expect_null(chasqui:::.studio_geometria(list(kind = "resize", text_width = 10,
    text_height = "bad"), diseno_imagen("Text")))
})

test_that("resized text frames roundtrip through JSON without changing old layouts", {
  old <- diseno_imagen("CERTIFICADO", tam = 40, negrita = TRUE)
  revised <- diseno_imagen("A longer text that wraps", ancho = 30,
    alto_texto = 12, tam = 18)
  file <- tempfile(fileext = ".json")
  on.exit(unlink(file))
  guardar_diseno(list(old, revised), file)
  saved <- leer_diseno(file)
  expect_equal(saved[[1]]$alto_texto, 0)
  expect_equal(saved[[1]]$ancho, 0)
  expect_equal(saved[[2]]$alto_texto, 12)
  expect_equal(saved[[2]]$ancho, 30)
  # A minimum frame height must not change rasterized text appearance.
  bg <- tempfile(fileext = ".png")
  on.exit(unlink(bg), add = TRUE)
  magick::image_write(magick::image_blank(600, 400, "white"), bg)
  taller <- old
  taller$alto_texto <- 25
  a <- renderizar_imagen(bg, list(old), list())
  b <- renderizar_imagen(bg, list(taller), list())
  expect_identical(as.integer(magick::image_data(a)),
    as.integer(magick::image_data(b)))
})

test_that("the studio provides eight grips and keeps precision inputs advanced", {
  js <- paste(readLines(system.file("app", "www", "chasqui-studio.js",
    package = "chasqui"), warn = FALSE), collapse = "\n")
  ui <- paste(readLines(system.file("app", "ui.R", package = "chasqui"),
    warn = FALSE), collapse = "\n")
  expect_match(js, "'nw', 'n', 'ne', 'e', 'se', 's', 'sw', 'w'", fixed = TRUE)
  expect_match(js, "text_width: el.text_width", fixed = TRUE)
  # The advanced panel uses a compact label, while the same precision
  # inputs remain available inside a collapsed <details> section.
  expect_match(ui, 'tags$details(class = "ch-studio-details"', fixed = TRUE)
  expect_match(ui, 'tags$summary("Advanced")', fixed = TRUE)
  expect_match(ui, 'sliderInput("el_x"', fixed = TRUE)
  expect_match(ui, 'sliderInput("el_y"', fixed = TRUE)
  expect_match(ui, 'sliderInput("el_ancho"', fixed = TRUE)
  expect_match(ui, 'sliderInput("el_alto_texto"', fixed = TRUE)
})
