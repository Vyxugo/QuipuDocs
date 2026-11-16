# Phase 8.1.2.2: certificate Source consistency, no regression in Word.

# These are behavior-level tests of mapping into the actual canvas values.
# They complement the browser interaction checks in the installation guide.
test_that("the suggested column is the effective certificate source", {
  data <- data.frame(
    nombre = c("Ing. Ana Pérez Quispe", "Dra. María Salazar Rojas"),
    cargo = c("Gerente General", "Jefa de la Estación Experimental"),
    enlace = c("https://example.org/uno", "https://example.org/dos"),
    stringsAsFactors = FALSE
  )
  fields <- c("participante", "rol", "enlace")
  cols <- names(data)
  sources <- list()  # before the initialization observer has run
  effective <- vapply(fields,
    function(x) quipu:::.studio_fuente_efectiva(x, sources, cols),
    character(1))
  expect_identical(unname(effective), c("nombre", "__manual__", "enlace"))

  sources$rol <- "cargo"
  effective <- vapply(fields,
    function(x) quipu:::.studio_fuente_efectiva(x, sources, cols),
    character(1))
  config <- stats::setNames(lapply(fields, function(x) {
    src <- effective[[x]]
    if (src == "__manual__") list(origen = "manual", valor = "")
    else list(origen = "columna", valor = src)
  }), fields)
  mapped <- mapear_datos(data, fields, config)
  expect_equal(nrow(mapped), 2L)
  expect_identical(mapped$participante, data$nombre)
  expect_identical(mapped$rol, data$cargo)
  expect_identical(mapped$enlace, data$enlace)
  row <- valores_fila(mapped, 2L)
  expect_identical(quipu:::.studio_texto(
    diseno_imagen("Se reconoce a {{participante}} como {{rol}}"), row),
    "Se reconoce a Dra. María Salazar Rojas como Jefa de la Estación Experimental")
})

test_that("an explicit manual or alternative source wins over suggestions", {
  cols <- c("nombre", "cargo", "enlace")
  expect_identical(quipu:::.studio_fuente_efectiva(
    "participante", list(participante = "cargo"), cols), "cargo")
  expect_identical(quipu:::.studio_fuente_efectiva(
    "participante", list(participante = "__manual__"), cols), "__manual__")
  expect_identical(quipu:::.studio_fuente_efectiva(
    "participante", list(participante = "not-a-column"), cols), "nombre")
  expect_identical(quipu:::.studio_fuente_efectiva(
    "desconocido", list(), cols), "__manual__")
  # Word still uses the older automatic rule: participante is not renamed.
  expect_identical(unname(mapeo_automatico("participante", cols)), "__manual__")
})

test_that("QR rendering and empty/missing source are distinguished", {
  qr <- diseno_imagen("{{enlace}}", tipo = "qr", tam = 80,
    qr_fondo = "transparent", color = "#006070")
  ready <- quipu:::.studio_objeto(qr,
    list(enlace = "https://example.org/documento"), canvas_width = 800L,
    canvas_height = 600L)
  expect_identical(ready$type, "qr")
  expect_true(is.character(ready$src) && startsWith(ready$src, "data:image/png;base64,"))
  expect_null(ready$error)
  empty <- quipu:::.studio_objeto(qr, list(enlace = ""))
  expect_null(empty$src)
  expect_match(empty$error, "source is empty", fixed = TRUE)
  unassigned <- quipu:::.studio_objeto(qr, list(enlace = ""),
    unassigned = "enlace")
  expect_null(unassigned$src)
  expect_match(unassigned$error, "select a data source", fixed = TRUE)
})

test_that("media failures explain the source without exposing its content", {
  img <- diseno_imagen("{{foto}}", tipo = "imagen")
  value <- "file:///private/SECRET_DO_NOT_SHOW.png"
  result <- quipu:::.studio_objeto(img, list(foto = value))
  expect_null(result$src)
  expect_match(result$error, "Image unavailable", fixed = TRUE)
  expect_false(grepl("SECRET_DO_NOT_SHOW", result$error, fixed = TRUE))
})

test_that("certificate browser uses native controls and cannot move Preview", {
  root <- system.file("app", package = "quipu")
  server <- paste(readLines(file.path(root, "server.R"), warn = FALSE), collapse = "\n")
  browser <- paste(readLines(file.path(root, "www", "quipu-studio.js"),
    warn = FALSE), collapse = "\n")
  legacy <- paste(readLines(file.path(root, "www", "quipu.js"),
    warn = FALSE), collapse = "\n")
  # La asignación de fuentes ahora vive en dos módulos especializados.
  leer_modulo <- function(nombre) paste(readLines(file.path(root, "modulos", "servidor",
    paste0(nombre, ".R")), warn = FALSE), collapse = "\n")
  interfaz <- leer_modulo("mapeo_interfaz")
  valores <- leer_modulo("mapeo_valores")
  expect_match(interfaz, 'selectize = !identical(rv$tipo, "imagen")', fixed = TRUE)
  expect_match(server, 'selectize = FALSE', fixed = TRUE)
  expect_match(valores, '.studio_fuente_efectiva(x, rv$studio_sources', fixed = TRUE)
  expect_match(browser, 'mirroredChanges', fixed = TRUE)
  expect_match(browser, 'confirmedSequence', fixed = TRUE)
  expect_match(browser, 'mappingEpoch', fixed = TRUE)
  expect_match(browser, 'finishCommit(false)', fixed = TRUE)
  expect_false(grepl("clic_pct", server, fixed = TRUE))
  expect_false(grepl("clic_pct", legacy, fixed = TRUE))
  expect_false(grepl("el.text || 'Text'", browser, fixed = TRUE))
})
test_that("Source ACK captures reactive values before the flush callback", {
  # Regression for: Can't access reactive value 'studio_sources'
  # outside of reactive consumer after editing Source in Certificate studio.
  path <- system.file("app", "server.R", package = "quipu")
  server_lines <- readLines(path, warn = FALSE)
  indices <- grep("chasqui_studio_mapping_ack", server_lines, fixed = TRUE)
  expect_length(indices, 1L)
  i <- indices[[1L]]
  callback <- server_lines[seq.int(i - 1L, i + 3L)]
  expect_true(any(grepl("source = acknowledged_source", callback, fixed = TRUE)))
  expect_false(any(grepl("rv$studio_sources", callback, fixed = TRUE)))
  expect_false(any(grepl("rv$datos", callback, fixed = TRUE)))
  expect_true(any(grepl("acknowledged_source <- quipu:::.studio_fuente_efectiva(",
                        server_lines[seq.int(i - 8L, i - 2L)], fixed = TRUE)))
})
