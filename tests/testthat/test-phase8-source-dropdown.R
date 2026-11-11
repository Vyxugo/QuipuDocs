# Phase 8.1.2.1 — certificate field source stability and browser sync.

test_that("participant maps to an unambiguous nombre column, Word rules stay unchanged", {
  sources <- chasqui:::.studio_fuentes_iniciales(
    c("participante", "rol"), c("nombre", "cargo"))
  expect_identical(sources$participante, "nombre")
  expect_identical(sources$rol, "__manual__")
  expect_identical(mapeo_automatico("participante", "nombre")[[1]],
                   "__manual__")
  # Exact matches have precedence over the certificate-only suggestion.
  expect_identical(chasqui:::.studio_sugerencias("participante",
    c("nombre", "participante"))[[1]], "participante")
  # Do not silently select one of two ambiguous candidate columns.
  expect_identical(chasqui:::.studio_sugerencias("participante",
    c("Nombre", "nombre"))[[1]], "__manual__")
})

test_that("explicit source selections survive a refresh of the marker set", {
  fields <- c("participante", "rol")
  cols <- c("nombre", "cargo", "enlace")
  initial <- chasqui:::.studio_fuentes_iniciales(fields, cols)
  expect_identical(initial$participante, "nombre")
  initial$participante <- "cargo"
  initial$rol <- "nombre"
  renewed <- chasqui:::.studio_fuentes_iniciales(c(fields, "enlace"), cols,
    initial, explicitas = fields)
  expect_identical(renewed$participante, "cargo")
  expect_identical(renewed$rol, "nombre")
  expect_identical(renewed$enlace, "enlace")
  initial$participante <- "__manual__"
  expect_identical(chasqui:::.studio_fuentes_iniciales(fields, cols,
    initial, explicitas = fields)$participante, "__manual__")
})

test_that("source dropdown synchronization avoids repeated Shiny select updates", {
  server <- paste(readLines(system.file("app", "server.R", package="chasqui"),
    warn=FALSE), collapse="\n")
  js <- paste(readLines(system.file("app", "www", "chasqui-studio.js",
    package="chasqui"), warn=FALSE), collapse="\n")
  expect_match(server, "chasqui_studio_mapping_state", fixed=TRUE)
  expect_match(server, "chasqui_studio_mapping_ack", fixed=TRUE)
  expect_match(js, "pendingSources", fixed=TRUE)
  expect_match(js, "resyncSources", fixed=TRUE)
  expect_match(js, "document.activeElement === other", fixed=TRUE)
  expect_match(js, "chasqui_studio_mapping_ack", fixed=TRUE)
  source_observer <- sub("(?s)^.*?observeEvent\\(list\\(rv\\$studio_sources,", "", server,
    perl=TRUE)
  # No updateSelectInput() loops inside the authoritative source observer.
  source_observer <- strsplit(source_observer, "observeEvent(rv$studio_manuals", fixed=TRUE)[[1]][1]
  expect_false(grepl("updateSelectInput", source_observer, fixed=TRUE))
})
