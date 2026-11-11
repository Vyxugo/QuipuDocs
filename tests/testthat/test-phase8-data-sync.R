# Phase 8.1.2: one mapping per marker, even when the marker occurs inside
# manual text or in several separate design objects.

test_that("suggestions do not overwrite an explicitly selected source", {
  fields <- c("rol", "enlace", "imagen")
  cols <- c("nombre", "cargo", "enlace", "imagen")
  defaults <- chasqui:::.studio_fuentes_iniciales(fields, cols)
  expect_identical(defaults$enlace, "enlace")
  expect_identical(defaults$imagen, "imagen")
  expect_identical(defaults$rol, "__manual__")

  current <- defaults
  current$rol <- "cargo"
  updated <- chasqui:::.studio_fuentes_iniciales(fields, cols, current, "rol")
  expect_identical(updated$rol, "cargo")
  expect_identical(updated$enlace, "enlace")
  expect_identical(updated$imagen, "imagen")

  # A newer explicit choice wins even if a default now exists.
  current$rol <- "nombre"
  expect_identical(chasqui:::.studio_fuentes_iniciales(fields, cols, current, "rol")$rol,
                   "nombre")
  # Without an explicit choice, automatic matching can respond to new data.
  expect_identical(chasqui:::.studio_fuentes_iniciales(fields,
    c(cols, "rol"), current, character())$rol, "rol")
})

test_that("sources are validated against current fields and columns", {
  allowed <- c("rol", "enlace")
  columns <- c("nombre", "cargo", "enlace", "imagen")
  valid <- chasqui:::.studio_fuente_valida
  expect_true(valid("rol", "cargo", allowed, columns))
  expect_true(valid("rol", "nombre", allowed, columns))
  expect_true(valid("enlace", "__manual__", allowed, columns))
  expect_false(valid("unknown", "cargo", allowed, columns))
  expect_false(valid("rol", "nonexistent", allowed, columns))
  expect_false(valid("rol", c("cargo", "nombre"), allowed, columns))
  expect_false(valid("rol", NA_character_, allowed, columns))
})

test_that("compound text markers are recognized without editing fixed text", {
  el <- diseno_imagen("Por su participación en calidad de {{rol}} en {{institucion}}")
  expect_identical(chasqui:::.studio_campos_objeto(el), c("rol", "institucion"))
  v <- list(rol = "Jefa de Estación", institucion = "Universidad")
  expect_identical(chasqui:::.studio_texto(el, v),
    "Por su participación en calidad de Jefa de Estación en Universidad")
  expect_identical(el$texto,
    "Por su participación en calidad de {{rol}} en {{institucion}}")
  qr <- diseno_imagen("{{enlace}}", tipo = "qr")
  expect_identical(chasqui:::.studio_campos_objeto(qr), "enlace")
  expect_identical(chasqui:::.studio_campos_objeto(
    diseno_imagen("CERTIFICADO")), character())
})

test_that("several objects can use a field without sharing visual properties", {
  a <- diseno_imagen("{{nombre}}", tam = 36, x = 35)
  b <- diseno_imagen("Se certifica a {{nombre}}", tam = 16, x = 80)
  m <- list(nombre = list(origen = "columna", valor = "nombre"))
  data <- data.frame(nombre = c("Ana", "María"), stringsAsFactors = FALSE)
  mapped <- mapear_datos(data, "nombre", m)
  expect_identical(mapped$nombre, c("Ana", "María"))
  expect_identical(chasqui:::.studio_texto(a, list(nombre = mapped$nombre[2])), "María")
  expect_identical(chasqui:::.studio_texto(b, list(nombre = mapped$nombre[2])),
    "Se certifica a María")
  expect_identical(a$tam, 36)
  expect_identical(b$tam, 16)
  expect_identical(a$x, 35)
  expect_identical(b$x, 80)
})

test_that("the browser and server use a last-change protocol", {
  server <- paste(readLines(system.file("app", "server.R", package = "chasqui"),
    warn = FALSE), collapse = "\n")
  js <- paste(readLines(system.file("app", "www", "chasqui-studio.js",
    package = "chasqui"), warn = FALSE), collapse = "\n")
  ui <- paste(readLines(system.file("app", "ui.R", package = "chasqui"),
    warn = FALSE), collapse = "\n")
  expect_match(server, "studio_mapping_action", fixed = TRUE)
  expect_match(server, "studio_last_seq", fixed = TRUE)
  expect_match(server, "studio_snapshot <- debounce", fixed = TRUE)
  expect_match(js, "lastRenderRevision", fixed = TRUE)
  expect_match(js, "mirrorSource", fixed = TRUE)
  expect_match(js, "studio_media_action", fixed = TRUE)
  # The field-insertion action is still present; only its visible label
  # was shortened in Phase 8.2.1.
  expect_match(ui, 'selectizeInput("el_campo", "Insert field"', fixed = TRUE)
  expect_match(ui, 'id = "studio_insert_field"', fixed = TRUE)
  expect_false(grepl("Append field", ui, fixed = TRUE))
})
