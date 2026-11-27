test_that("Preview and export use the same confirmed text geometry", {
  background <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(1000, 625, color = "white"),
    path = background)
  values <- list(fecha = "October 13, 2026", nombre = "Ana Pérez Quispe")
  items <- list(
    new_certificate_element("CERTIFICADO", x = 50, y = 24, size = 42,
      alignment = "center", bold = TRUE),
    new_certificate_element("Chachapoyas, {{fecha}}", x = 80, y = 75,
      size = 17, text_width = 28, text_height = 10, alignment = "right"),
    new_certificate_element("{{nombre}}\nSegunda línea", x = 50,
      y = 52, size = 24, text_width = 60, alignment = "center")
  )
  for (width in c(650, 1000, 1200)) {
    exact <- render_certificate(background, items, values,
      output_width = width, preview = FALSE)
    preview <- render_certificate(background, items, values,
      output_width = width, preview = TRUE)
    expect_equal(magick::image_info(exact)$width[[1L]], width)
    expect_identical(magick::image_data(exact, channels = "rgba"),
      magick::image_data(preview, channels = "rgba"))
  }
})

test_that("Both translation catalogs include the save and history controls", {
  read_catalog <- function(language) {
    path <- system.file("app", "i18n", paste0(language, ".json"),
      package = "QuipuDocs")
    jsonlite::fromJSON(path)
  }
  en <- read_catalog("en")
  es <- read_catalog("es")
  required <- c("ui.browser.studio_saving", "ui.browser.studio_saved",
    "ui.browser.studio_error", "ui.static.undo", "ui.static.redo",
    "ui.static.retry_saving", "ui.generation.previous_snapshot")
  for (key in required) {
    expect_true(nzchar(en[[key]]), info = key)
    expect_true(nzchar(es[[key]]), info = key)
  }
})
