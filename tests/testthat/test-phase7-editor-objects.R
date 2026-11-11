# Phase 7 of the updated editor plan: stable IDs and independent objects.
# The interactive canvas will be implemented separately in phase 8.

.f7e_element <- function(text, ...) diseno_imagen(text, ...)

.f7e_ids <- function(elements) vapply(elements, function(e) e$id, character(1))

test_that("each certificate element has a stable, distinct, valid identity", {
  elements <- list(
    .f7e_element("{{nombre}}", tipo = "texto"),
    .f7e_element("{{foto}}", tipo = "imagen"),
    .f7e_element("{{url}}", tipo = "qr")
  )
  ids <- .f7e_ids(elements)
  expect_length(unique(ids), 3L)
  expect_true(all(grepl("^[A-Za-z][A-Za-z0-9_-]+$", ids)))
  expect_error(.f7e_element("Text", id = "bad id"), "Element id")
  expect_error(.f7e_element("Text", id = 99), "Element id")
  expect_identical(.indice_elemento_diseno(elements, ids[[2L]]), 2L)
  expect_null(.indice_elemento_diseno(elements, "missing"))
})

test_that("legacy JSON receives stable IDs without changing appearance", {
  old <- system.file("plantillas", "certificado_diseno.json", package = "chasqui")
  elements <- leer_diseno(old)
  ids <- .f7e_ids(elements)
  expect_length(unique(ids), length(elements))
  expect_true(all(nzchar(ids)))
  expect_equal(elements[[11L]]$tam, 95)
  f <- tempfile(fileext = ".json")
  guardar_diseno(elements, f)
  roundtrip <- leer_diseno(f)
  expect_identical(.f7e_ids(roundtrip), ids)
  expect_equal(roundtrip, elements)
})

test_that("duplicate imported IDs are repaired without changing their properties", {
  original <- list(
    .f7e_element("{{nombre}}", id = "el_repeated", x = 20),
    .f7e_element("{{nombre}}", id = "el_repeated", x = 70),
    .f7e_element("{{foto}}", tipo = "imagen", id = "el_other")
  )
  f <- tempfile(fileext = ".json")
  jsonlite::write_json(list(elementos = original), f, auto_unbox = TRUE)
  loaded <- leer_diseno(f)
  expect_identical(loaded[[1L]]$id, "el_repeated")
  expect_identical(loaded[[3L]]$id, "el_other")
  expect_length(unique(.f7e_ids(loaded)), 3L)
  expect_equal(loaded[[2L]]$x, 70)
  original[[2L]]$id <- "invalid id with spaces"
  jsonlite::write_json(list(elementos = original), f, auto_unbox = TRUE)
  repaired <- leer_diseno(f)
  expect_length(unique(.f7e_ids(repaired)), 3L)
  expect_true(all(vapply(repaired, function(e) .id_valido_diseno(e$id), logical(1))))
})

test_that("updating an object by ID never updates another object", {
  els <- list(
    .f7e_element("{{nombre}}", tam = 30),
    .f7e_element("{{institucion}}", tam = 16),
    .f7e_element("{{foto}}", tipo = "imagen", image_width = 12)
  )
  old <- els
  id <- els[[2L]]$id
  changed <- .actualizar_elemento_diseno(els, id,
    list(tam = 42, x = 80, texto = "{{cargo}}"))
  expect_equal(changed[[2L]]$tam, 42)
  expect_equal(changed[[2L]]$x, 80)
  expect_identical(changed[[2L]]$texto, "{{cargo}}")
  expect_identical(.f7e_ids(changed), .f7e_ids(old))
  expect_identical(changed[[1L]], old[[1L]])
  expect_identical(changed[[3L]], old[[3L]])
  expect_identical(els, old)
  expect_error(.actualizar_elemento_diseno(els, id, list(id = "el_hijack")), "Invalid")
  expect_error(.actualizar_elemento_diseno(els, "missing", list(tam = 20)), "no longer exists")
})

test_that("duplicating and deleting objects preserves remaining IDs and configuration", {
  els <- list(.f7e_element("{{nombre}}", tam = 25),
              .f7e_element("{{foto}}", tipo = "imagen", image_fit = "fill", image_width = 22),
              .f7e_element("{{url}}", tipo = "qr", tam = 90))
  id <- els[[2L]]$id
  doubled <- .duplicar_elemento_diseno(els, id)
  expect_length(doubled, 4L)
  expect_identical(doubled[[1L]], els[[1L]])
  expect_identical(doubled[[2L]], els[[2L]])
  expect_identical(doubled[[4L]], els[[3L]])
  expect_false(identical(doubled[[3L]]$id, id))
  expect_identical(doubled[[3L]]$image_fit, "fill")
  expect_identical(doubled[[3L]]$image_width, 22)
  expect_equal(doubled[[3L]]$x, els[[2L]]$x + 2)
  changed <- .actualizar_elemento_diseno(doubled, doubled[[3L]]$id,
                                        list(image_width = 10))
  expect_equal(changed[[3L]]$image_width, 10)
  expect_identical(changed[[2L]], els[[2L]])
  remaining <- .eliminar_elemento_diseno(changed, id)
  expect_length(remaining, 3L)
  expect_identical(remaining[[2L]]$id, doubled[[3L]]$id)
  expect_identical(remaining[[3L]], els[[3L]])
})

test_that("settings JSON retains element identity without changing map semantics", {
  map <- list(nombre = list(origen = "columna", valor = "nombre"))
  els <- list(.f7e_element("{{nombre}}"),
              .f7e_element("{{nombre}}", x = 80))
  f <- tempfile(fileext = ".json")
  guardar_config(map, els, f)
  loaded <- leer_config(f)
  expect_equal(loaded$mapeo, map)
  expect_equal(loaded$elementos, els)
  expect_identical(.f7e_ids(loaded$elementos), .f7e_ids(els))
})

test_that("element ID does not change the rendering of certificate images", {
  bg <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(700, 400, "white"), bg)
  old <- list(.f7e_element("{{nombre}}", x = 50, y = 35))
  new <- old
  new[[1L]]$id <- "el_new_identity"
  img1 <- renderizar_imagen(bg, old, list(nombre = "Ana"))
  img2 <- renderizar_imagen(bg, new, list(nombre = "Ana"))
  expect_identical(as.integer(magick::image_data(img1)),
                   as.integer(magick::image_data(img2)))
})
