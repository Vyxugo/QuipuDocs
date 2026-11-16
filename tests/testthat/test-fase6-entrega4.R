# Selección de hojas por nombre y encabezado fijo.

.leer_fase64 <- function(ruta) {
  archivo <- system.file("app", ruta, package = "quipu", mustWork = TRUE)
  paste(readLines(archivo, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

.entorno_fase64 <- function() {
  e <- new.env(parent = globalenv())
  sys.source(system.file("app", "modulos", "hojas_utilidades.R",
                         package = "quipu", mustWork = TRUE), envir = e)
  sys.source(system.file("app", "google-auth.R",
                         package = "quipu", mustWork = TRUE), envir = e)
  e
}

test_that("el libro Excel descubre sus pestañas por su nombre", {
  e <- .entorno_fase64()
  ruta <- system.file("plantillas", "datos_ejemplo.xlsx", package = "quipu")
  expect_true(file.exists(ruta))
  nombres <- e$qp_hojas_excel(ruta, "datos_ejemplo.xlsx")
  expect_true(all(c("oficios", "certificados") %in% nombres))
  # Los uploads de Shiny no conservan extensión; se crea copia temporal.
  copia <- tempfile("upload_", fileext = "")
  expect_true(file.copy(ruta, copia))
  on.exit(unlink(copia), add = TRUE)
  expect_identical(e$qp_hojas_excel(copia, "datos_ejemplo.xlsx"), nombres)
  expect_error(e$qp_hojas_excel(copia, "datos_ejemplo.csv"), "requiere Excel")
  expect_error(e$qp_nombres_hojas(c("Hoja", "Hoja")), "nombres válidos")
  expect_identical(e$qp_nombres_hojas(c("1", "Datos 2026")), c("1", "Datos 2026"))
})

test_that("la detección Google admite URL real y no consulta fragmentos", {
  e <- .entorno_fase64()
  url <- "https://docs.google.com/spreadsheets/d/abcdefghijklmnop12345/edit#gid=0"
  expect_true(e$qp_url_hojas_google_valida(url))
  expect_false(e$qp_url_hojas_google_valida("https://example.com/spreadsheets/d/abcdefghijklmnop"))
  expect_false(e$qp_url_hojas_google_valida("https://docs.google.com/spreadsheets/d/abc"))
  expect_false(e$qp_url_hojas_google_valida("http://docs.google.com/spreadsheets/d/abcdefghijklmnop"))
})

test_that("Google lista primero con la cuenta guardada y usa acceso público de respaldo", {
  e <- .entorno_fase64()
  historial <- character()
  lector <- function(url, privada, token = NULL) {
    historial <<- c(historial, if (privada) "privada" else "publica")
    if (privada) stop("403 PERMISSION_DENIED")
    c("Datos", "Certificados")
  }
  r <- e$ch_google_list_sheets_auto("url", token = "falso", list_fn = lector)
  expect_identical(r$nombres, c("Datos", "Certificados"))
  expect_false(r$authenticated)
  expect_identical(historial, c("privada", "publica"))
  historial <- character()
  ok <- function(url, privada, token = NULL) {
    historial <<- c(historial, if (privada) "privada" else "publica")
    c("1", "Hoja principal")
  }
  r2 <- e$ch_google_list_sheets_auto("url", token = "falso", list_fn = ok)
  expect_true(r2$authenticated)
  expect_identical(r2$nombres, c("1", "Hoja principal"))
  expect_identical(historial, "privada")
})

test_that("Google no reintenta anónimo ante fallas de red ni consulta una tabla", {
  e <- .entorno_fase64()
  historial <- character()
  falla <- function(url, privada, token = NULL) {
    historial <<- c(historial, if (privada) "privada" else "publica")
    stop("network timeout")
  }
  expect_error(e$ch_google_list_sheets_auto("url", token = "falso", list_fn = falla),
               "network timeout")
  expect_identical(historial, "privada")
  expect_true(grepl("sheet_names(url)", .leer_fase64("google-auth.R"), fixed = TRUE))
})

test_that("el selector muestra nombres y permite edición manual de respaldo", {
  ui <- .leer_fase64("ui.R")
  servidor <- .leer_fase64("server.R")
  modulo <- .leer_fase64(file.path("modulos", "servidor", "hojas_fuentes.R"))
  auxiliar <- .leer_fase64(file.path("modulos", "servidor", "auxiliares_sesion.R"))
  expect_match(ui, 'uiOutput("hojas_selector_ui")', fixed = TRUE)
  expect_match(servidor, 'cargar_modulo_servidor("hojas_fuentes")', fixed = TRUE)
  expect_match(modulo, 'selectInput("hoja", "Sheet"', fixed = TRUE)
  expect_match(modulo, 'textInput("hoja", "Sheet (name or number)"', fixed = TRUE)
  expect_match(modulo, 'qp_actualizar_hojas', fixed = TRUE)
  expect_match(modulo, 'c("xlsx", "xls", "xlsm")', fixed = TRUE)
  expect_match(modulo, 'shiny::debounce(', fixed = TRUE)
  expect_match(auxiliar, 'return(h)', fixed = TRUE)
  expect_match(auxiliar, 'hojas_catalogo()', fixed = TRUE)
  expect_false(grepl('google_images', modulo, fixed = TRUE))
})

test_that("el servidor comparte los iconos con los controles reactivos", {
  servidor <- .leer_fase64("server.R")
  componentes <- .leer_fase64(file.path("modulos", "componentes_ui.R"))
  hojas <- .leer_fase64(file.path("modulos", "servidor", "hojas_fuentes.R"))
  expect_match(componentes, "icono_quipu <- function(nombre)", fixed = TRUE)
  expect_match(servidor, '"modulos", "componentes_ui.R"), local = TRUE)',
               fixed = TRUE)
  expect_match(hojas, 'icono_quipu("circle-check")', fixed = TRUE)
  expect_match(hojas, 'icono_quipu("info")', fixed = TRUE)
  expect_true(file.exists(system.file("app", "www", "iconos",
                                      "circle-check.svg", package = "quipu")))
  expect_true(file.exists(system.file("app", "www", "iconos",
                                      "info.svg", package = "quipu")))
})

test_that("el encabezado compacto sigue fijo sin bloquear el editor", {
  css <- .leer_fase64(file.path("www", "quipu.css"))
  expect_match(css, '--qp-navbar-height: 48px', fixed = TRUE)
  expect_match(css, 'position:sticky !important;', fixed = TRUE)
  expect_match(css, 'z-index:1050;', fixed = TRUE)
  expect_match(css, '.ch-studio-toolbar { top:var(--qp-navbar-height); }', fixed = TRUE)
  expect_match(css, '.qp-data-sheet-input .form-group', fixed = TRUE)
})

test_that("el logotipo de Quipu no tiene subrayado permanente", {
  css <- .leer_fase64(file.path("www", "quipu.css"))
  coincidencia <- regexpr("\\.navbar \\.marca\\s*\\{[^}]*\\}", css, perl = TRUE)
  expect_gt(as.integer(coincidencia), 0L)
  marca <- regmatches(css, coincidencia)[[1L]]
  expect_false(grepl("border-bottom", marca, fixed = TRUE))
  expect_match(css, ".navbar .nav-link.active", fixed = TRUE)
})
