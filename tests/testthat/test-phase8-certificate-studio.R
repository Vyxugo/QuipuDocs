test_that("studio canvas geometry edits only the requested property", {
  el <- diseno_imagen("{{name}}", x = 50, y = 45, tam = 32)
  expect_equal(chasqui:::.studio_geometria(list(kind = "move", x = 87.31, y = 12.12), el),
    list(x = 87.5, y = 12))
  expect_equal(chasqui:::.studio_geometria(list(kind = "resize", size = 48.2), el),
    list(tam = 48))
  expect_null(chasqui:::.studio_geometria(list(kind = "move", x = Inf, y = 20), el))
  expect_null(chasqui:::.studio_geometria(list(kind = "move", x = "50", y = 20), el))
  expect_null(chasqui:::.studio_geometria(list(kind = "select"), el))
  image <- diseno_imagen("{{photo}}", tipo = "imagen", image_width = 20, image_height = 25)
  expect_equal(chasqui:::.studio_geometria(
    list(kind = "resize", width = 24.8, height = 30.1), image),
    list(image_width = 25, image_height = 30))
})

test_that("studio preview resolves text but does not change its source object", {
  a <- diseno_imagen("{{name}}", x = 32, y = 60, tam = 18, negrita = TRUE)
  b <- diseno_imagen("{{name}}", x = 75, y = 30, tam = 40, color = "#FF0000")
  original <- list(a, b)
  va <- list(name = "Ana Pérez")
  pa <- chasqui:::.studio_objeto(a, va)
  pb <- chasqui:::.studio_objeto(b, va)
  expect_equal(pa$text, "Ana Pérez")
  expect_equal(pb$text, "Ana Pérez")
  expect_equal(pa$size, 18)
  expect_equal(pb$size, 40)
  expect_true(pa$bold)
  expect_equal(pb$color, "#FF0000")
  expect_identical(original, list(a, b))
  expect_equal(chasqui:::.studio_texto(a, list(), unassigned = "name"), "{{name}}")
})

test_that("studio background and QR are self-contained local image assets", {
  path <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(240, 120, "white"), path)
  on.exit(unlink(path), add = TRUE)
  bg <- chasqui:::.studio_background(path)
  expect_equal(bg$width, 240)
  expect_equal(bg$height, 120)
  expect_match(bg$src, "^data:image/png;base64,")
  qr <- diseno_imagen("{{code}}", tipo = "qr", tam = 100)
  out <- chasqui:::.studio_objeto(qr, list(code = "https://example.org/id/123"),
    canvas_width = 600)
  expect_match(out$src, "^data:image/png;base64,")
  expect_null(out$error)
  no_code <- chasqui:::.studio_objeto(qr, list(), unassigned = "code")
  expect_null(no_code$src)
})

test_that("installed studio has distinct Word and certificate workspaces", {
  ui_file <- system.file("app", "ui.R", package = "chasqui")
  expect_true(nzchar(ui_file))
  src <- paste(readLines(ui_file, warn = FALSE), collapse = "\n")
  expect_match(src, "studio_canvas_shell", fixed = TRUE)
  expect_match(src, "studio_mapeo", fixed = TRUE)
  expect_match(src, "fila_prev_word", fixed = TRUE)
  # Phase 8.2.1: Word and Certificate use a shared, compact header.
  # Check the distinct workspaces by their mode conditions, not old copy.
  expect_match(src, 'radioButtons("tipo", NULL', fixed = TRUE)
  expect_match(src, "input.tipo == 'word'", fixed = TRUE)
  expect_match(src, "input.tipo == 'imagen'", fixed = TRUE)
})
