# The supported Google Sheets workflow is URL-only. This suite guards the
# public Shiny interface against accidental reactivation of the experimental
# native CellImage / Apps Script bridge.

test_that("Image URL columns are recognized independently of their column name", {
  urls <- c(
    "https://example.org/photos/ana.jpg",
    "https://example.org/photos/luis.png?size=large",
    "https://example.org/photos/maria.webp"
  )
  expect_identical(quipu:::.detectar_contenido_columna(urls), "image_url")
  expect_identical(quipu:::render_as_inicial(
    quipu:::.detectar_contenido_columna(urls)), "image")
  expect_identical(quipu:::.detectar_contenido_columna(
    c("https://example.org/info.html")), "web_url")
})

test_that("Google Sheets retains the safe, URL-only default", {
  expect_identical(formals(leer_datos)$sheets_images, FALSE)
  expect_true(is.function(quipu:::.detectar_contenido_columna))
})

test_that("Shiny uses googlesheets4 without offering a native image bridge", {
  ui_path <- system.file("app", "ui.R", package = "quipu")
  server_path <- system.file("app", "server.R", package = "quipu")
  expect_true(nzchar(ui_path) && file.exists(ui_path))
  expect_true(nzchar(server_path) && file.exists(server_path))
  ui <- paste(readLines(ui_path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  server <- .codigo_servidor_modular()
  expect_match(ui, "direct HTTPS image URLs", fixed = TRUE)
  expect_match(ui, "IMAGE() formulas are not supported", fixed = TRUE)
  expect_false(grepl('checkboxInput\\("google_images"', ui))
  expect_false(grepl('input\\$google_images', server))
  expect_false(grepl('CHASQUI_SHEETS_DEPLOYMENT_ID', server, fixed = TRUE))
  expect_false(grepl('session_token_provider', server, fixed = TRUE))
  helper <- paste(readLines(system.file("app", "google-auth.R", package = "quipu"),
                            warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  expect_match(server, 'ch_google_read_auto(input$url, hoja = hoja_val(), token = token)', fixed = TRUE)
  expect_match(helper, 'read_fn(url, hoja = hoja, privada = TRUE,', fixed = TRUE)
  expect_match(helper, 'read_fn(url, hoja = hoja, privada = FALSE)', fixed = TRUE)
})
