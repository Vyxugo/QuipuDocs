test_that("render types are normalized", {
  expect_equal(normalizar_render_as("Text"), "text")
  expect_equal(normalizar_render_as("QR code"), "qr")
  expect_equal(normalizar_render_as("Image"), "image")
  expect_equal(normalizar_render_as("texto"), "text")
  expect_equal(normalizar_render_as("imagen"), "image")
})

test_that("unsupported render types fail clearly", {
  expect_error(
    normalizar_render_as("video"),
    "Unsupported render type"
  )
})

test_that("initial render type follows detected content", {
  expect_equal(render_as_inicial("text"), "text")
  expect_equal(render_as_inicial("number"), "text")
  expect_equal(render_as_inicial("date"), "text")
  expect_equal(render_as_inicial("web_url"), "qr")
  expect_equal(render_as_inicial("image_url"), "image")
  expect_equal(render_as_inicial("embedded_image"), "image")
  expect_equal(render_as_inicial("empty"), "text")
  expect_equal(render_as_inicial("mixed"), "text")
})

test_that("field mappings separate source and representation", {
  x <- nuevo_mapeo_campo(
    field = "codigo",
    source = "enlace",
    detected_content = "web_url"
  )

  expect_true(es_mapeo_campo(x))
  expect_equal(x$field, "codigo")
  expect_equal(x$source, "enlace")
  expect_equal(x$detected_content, "web_url")
  expect_equal(x$render_as, "qr")
})

test_that("user can override the inferred representation", {
  x <- nuevo_mapeo_campo(
    field = "enlace_visible",
    source = "enlace",
    detected_content = "web_url",
    render_as = "Text"
  )

  expect_equal(x$render_as, "text")
})

test_that("the same source can have different representations", {
  qr <- nuevo_mapeo_campo(
    field = "codigo",
    source = "enlace",
    detected_content = "web_url",
    render_as = "QR code"
  )

  texto <- nuevo_mapeo_campo(
    field = "direccion_web",
    source = "enlace",
    detected_content = "web_url",
    render_as = "Text"
  )

  expect_equal(qr$source, texto$source)
  expect_equal(qr$render_as, "qr")
  expect_equal(texto$render_as, "text")
})
