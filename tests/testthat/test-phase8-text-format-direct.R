test_that("certificate toolbar accepts only validated text appearance changes", {
  text <- diseno_imagen("CERTIFICADO", tam = 36, fuente = "serif", color = "#103040")
  change <- chasqui:::.studio_formato_seguro
  expect_equal(change(text, "tam", 45), list(tam = 45))
  expect_equal(change(text, "fuente", "Georgia"), list(fuente = "Georgia"))
  expect_equal(change(text, "alineacion", "derecha"), list(alineacion = "derecha"))
  expect_equal(change(text, "negrita", TRUE), list(negrita = TRUE))
  expect_equal(change(text, "cursiva", FALSE), list(cursiva = FALSE))
  expect_equal(change(text, "color", "#a1B2c3"), list(color = "#a1B2c3"))
  expect_null(change(text, "tam", NaN))
  expect_null(change(text, "tam", 401))
  expect_null(change(text, "tam", "40"))
  expect_null(change(text, "fuente", "Unknown Font"))
  expect_null(change(text, "alineacion", "middle"))
  expect_null(change(text, "color", "not-a-color"))
  expect_null(change(text, "negrita", "yes"))
  expect_null(change(text, "id", "tampered"))
  qr <- diseno_imagen("{{url}}", tipo = "qr")
  expect_null(change(qr, "tam", 35))
  expect_null(change(qr, "color", "#000000"))
})

test_that("inline editing changes manual text but preserves linked text and fields", {
  safe <- chasqui:::.studio_texto_directo
  plain <- diseno_imagen("CERTIFICADO")
  expect_identical(safe(plain, "Nuevo título"), "Nuevo título")
  expect_identical(safe(plain, ""), "")
  expect_identical(safe(plain, "A\r\nB"), "A\nB")
  expect_null(safe(plain, "{{nombre}}"))
  expect_null(safe(plain, paste(rep("X", 5001), collapse = "")))
  expect_null(safe(plain, NA_character_))
  linked <- diseno_imagen("{{participante}}")
  mixed <- diseno_imagen("Se otorga a {{participante}}")
  expect_null(safe(linked, "Otra persona"))
  expect_null(safe(mixed, "Se otorga a otra persona"))
  expect_null(safe(diseno_imagen("{{marcador sin cerrar"), "Texto"))
  expect_null(safe(diseno_imagen("{{url}}", tipo = "qr"), "Otro QR"))
  expect_null(safe(diseno_imagen("{{imagen}}", tipo = "imagen"), "Una foto"))
})

test_that("inline editable flag reflects raw marker content not rendered data", {
  p <- diseno_imagen("Texto manual")
  d <- diseno_imagen("{{participante}}")
  m <- diseno_imagen("Estimado {{participante}}:")
  expect_true(chasqui:::.studio_objeto(p, list())$editable)
  expect_false(chasqui:::.studio_objeto(d, list(participante = "Ana"))$editable)
  expect_false(chasqui:::.studio_objeto(m, list(participante = "Ana"))$editable)
  expect_false(chasqui:::.studio_objeto(
    diseno_imagen("{{enlace}}", tipo = "qr"), list(enlace = "https://example.org"))$editable)
})

test_that("format and direct edit preserve geometry and the existing JSON model", {
  el <- diseno_imagen("CERTIFICADO", x = 39, y = 26, ancho = 32,
                     tam = 34, alto_texto = 15, color = "#306080")
  formatted <- chasqui:::.actualizar_elemento_diseno(list(el), el$id,
    chasqui:::.studio_formato_seguro(el, "fuente", "Georgia"))[[1L]]
  expect_equal(formatted$x, el$x)
  expect_equal(formatted$y, el$y)
  expect_equal(formatted$ancho, el$ancho)
  expect_equal(formatted$alto_texto, el$alto_texto)
  expect_equal(formatted$fuente, "Georgia")
  modified <- chasqui:::.actualizar_elemento_diseno(list(formatted), el$id,
    list(texto = chasqui:::.studio_texto_directo(formatted, "CONSTANCIA")))[[1L]]
  expect_identical(modified$id, el$id)
  expect_identical(modified$texto, "CONSTANCIA")
  expect_equal(modified$color, "#306080")
})

test_that("editor toolbar is scoped to certificates and preserves Word", {
  path <- system.file("app", "ui.R", package = "chasqui")
  if (!nzchar(path)) skip("Installed UI unavailable")
  ui <- paste(readLines(path, warn = FALSE), collapse = "\n")
  expect_match(ui, 'id = "studio_formatbar"', fixed = TRUE)
  expect_match(ui, 'id = "studio_font_size"', fixed = TRUE)
  expect_match(ui, 'id = "studio_font_color"', fixed = TRUE)
  expect_match(ui, 'Word retains its established workflow and field IDs', fixed = TRUE)
})
