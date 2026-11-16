# Regresiones visuales para el desplazamiento interno de DATA.

.leer_qp_scroll_css <- function() {
  ruta <- system.file("app", "www", "quipu.css", package = "quipu")
  paste(readLines(ruta, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("los paneles DATA tienen scroll independiente en escritorio", {
  css <- .leer_qp_scroll_css()
  expect_match(css, "parche de desplazamiento independiente en DATA", fixed = TRUE)
  expect_match(css, "@media (min-width: 981px) and (min-height: 640px)", fixed = TRUE)
  expect_match(css, ".qp-data-page > .bslib-grid > .qp-data-import", fixed = TRUE)
  expect_match(css, ".qp-data-page > .bslib-grid > .qp-data-preview", fixed = TRUE)
  expect_match(css, "overflow-y: auto;", fixed = TRUE)
  expect_match(css, "overscroll-behavior-y: contain;", fixed = TRUE)
  expect_match(css, ".qp-data-page .qp-data-preview .ch-data-table-area", fixed = TRUE)
  expect_match(css, "min-height: 0;", fixed = TRUE)
})

test_that("el encabezado sigue fijo y el scroll general no se bloquea", {
  css <- .leer_qp_scroll_css()
  expect_match(css, "margin-top: -.65rem;", fixed = TRUE)
  expect_match(css, "@media (max-width: 980px), (max-height: 639px)", fixed = TRUE)
  expect_match(css, "position:sticky !important;", fixed = TRUE)
  expect_false(grepl("body.bslib-page-navbar\\s*\\{[^}]*overflow\\s*:\\s*hidden", css, perl = TRUE))
  expect_match(css, "background:var(--qp-plata);", fixed = TRUE)
})

test_that("DATA conserva los controles reactivos y la tabla original", {
  ruta <- system.file("app", "ui.R", package = "quipu")
  ui <- paste(readLines(ruta, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  for (id in c("origen", "archivo", "url", "hojas_selector_ui", "cargar",
               "tabla", "tabla_manual", "msg_datos", "continuar_datos")) {
    expect_true(grepl(paste0('"', id, '"'), ui, fixed = TRUE), info = id)
  }
})
