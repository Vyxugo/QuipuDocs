# Phase 6 / Entrega 8: Google Drive file download and per-row batch preflight.
# These tests run offline. The DNS/HTTP transport is simulated intentionally.

.f68d_png <- function() {
  img <- magick::image_blank(width = 15L, height = 12L, color = "#2E7D94")
  magick::image_write(img, format = "png")
}

.f68d_resolve <- function(url, cache, fetcher, max_redirects = 3L) {
  .resolver_imagen_url_impl(url, cache, max_bytes = 10485760,
    timeout = 15, max_redirects = max_redirects,
    dns = function(host) "8.8.8.8", fetcher = fetcher)
}

.f68d_transport <- function(bytes, mime = "image/png", status = 200L,
                            location = NULL) {
  force(bytes); force(mime); force(status); force(location)
  function(url, archivo, host, ip, max_bytes, timeout) {
    writeBin(bytes, archivo)
    list(status_code = status, type = mime, location = location)
  }
}

test_that("public Drive file IDs are recognized only on strict HTTPS file routes", {
  id <- "1A2b3C4d5E6f7G8h9I0jK1lM2n3O4p5Q6r"
  fuente <- paste0("https://drive.google.com/file/d/", id, "/view?usp=sharing")
  expect_identical(.id_imagen_drive(fuente), id)
  expect_identical(.id_imagen_drive(paste0("https://drive.google.com/open?id=", id)), id)
  expect_identical(.id_imagen_drive(paste0("https://drive.google.com/uc?export=download&id=", id)), id)
  con_clave <- paste0(fuente, "&resourcekey=0-PublicKey9")
  expect_identical(.clave_recurso_drive(con_clave), "0-PublicKey9")
  expect_match(.urls_descarga_drive(id, .clave_recurso_drive(con_clave))[[1L]],
               "resourcekey=0-PublicKey9", fixed = TRUE)
  expect_identical(.tipo_url_imagen(fuente), "image_url")
  expect_identical(.detectar_contenido_columna(rep(fuente, 4)), "image_url")
  expect_identical(render_as_inicial(.tipo_url_imagen(fuente)), "image")
  for (invalida in c(
    paste0("http://drive.google.com/file/d/", id, "/view"),
    paste0("https://drive.google.com.evil.org/file/d/", id, "/view"),
    paste0("https://drive.google.com@evil.org/file/d/", id, "/view"),
    "https://drive.google.com/drive/u/0/my-drive",
    paste0("https://drive.google.com/file/d/", id, "/view/../../private"),
    "https://drive.google.com/file/d/short/view")) {
    expect_null(.id_imagen_drive(invalida), info = invalida)
  }
})

test_that("Drive preview link resolves to validated image and reuses session cache", {
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache))
  imagen <- .f68d_png()
  id <- "1A2b3C4d5E6f7G8h9I0jK1lM2n3O4p5Q6r"
  url <- paste0("https://drive.google.com/file/d/", id, "/view?usp=sharing")
  e <- new.env(parent = emptyenv()); e$urls <- character()
  transport <- function(url, archivo, host, ip, max_bytes, timeout) {
    e$urls <- c(e$urls, url)
    writeBin(imagen, archivo)
    list(status_code = 200L, type = "application/octet-stream", location = NULL)
  }
  res <- .f68d_resolve(url, cache, transport)
  expect_identical(res$status, "ok", info = res$error)
  expect_identical(res$mime, "image/png")
  expect_equal(res$width, 15L)
  expect_equal(res$height, 12L)
  expect_identical(e$urls, paste0("https://drive.google.com/uc?export=download&id=", id))
  expect_true(file.exists(res$local_path))
  cached <- .f68d_resolve(url, cache, transport)
  expect_identical(cached$local_path, res$local_path)
  expect_length(e$urls, 1L)
  expect_false(grepl(id, paste(unlist(res), collapse = " "), fixed = TRUE))
})

test_that("Drive HTML preview falls back to second verified download endpoint", {
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache))
  id <- "1A2b3C4d5E6f7G8h9I0jK1lM2n3O4p5Q6r"
  e <- new.env(parent = emptyenv()); e$urls <- character()
  bytes <- .f68d_png()
  transport <- function(url, archivo, host, ip, max_bytes, timeout) {
    e$urls <- c(e$urls, url)
    if (length(e$urls) == 1L) {
      writeBin(charToRaw("<html>Google sign in</html>"), archivo)
      return(list(status_code = 200L, type = "text/html", location = NULL))
    }
    writeBin(bytes, archivo)
    list(status_code = 200L, type = "image/png", location = NULL)
  }
  res <- .f68d_resolve(paste0("https://drive.google.com/file/d/", id, "/view"),
                       cache, transport)
  expect_identical(res$status, "ok", info = res$error)
  expect_length(e$urls, 2L)
  expect_match(e$urls[[2L]], "^https://drive.usercontent.google.com/download", fixed = FALSE)
})

test_that("private Drive file remains unavailable without leaking source ID", {
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache))
  id <- "1A2b3C4d5E6f7G8h9I0jK1lM2n3O4p5Q6r"
  url <- paste0("https://drive.google.com/file/d/", id, "/view?usp=sharing")
  res <- .f68d_resolve(url, cache,
    .f68d_transport(charToRaw("Permission denied"), "text/html", 403L))
  expect_identical(res$status, "error")
  expect_match(res$error, "Anyone with the link", fixed = TRUE)
  expect_match(res$error, "HTTP 403", fixed = TRUE)
  expect_false(grepl(id, res$error, fixed = TRUE))
  expect_null(res$local_path)
})

test_that("unsafe redirected Drive download is never fetched", {
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache))
  id <- "1A2b3C4d5E6f7G8h9I0jK1lM2n3O4p5Q6r"
  e <- new.env(parent = emptyenv()); e$urls <- character()
  transport <- function(url, archivo, host, ip, max_bytes, timeout) {
    e$urls <- c(e$urls, url)
    list(status_code = 302L, type = "text/html",
         location = "http://169.254.169.254/latest/meta-data")
  }
  res <- .f68d_resolve(paste0("https://drive.google.com/file/d/", id, "/view"),
                       cache, transport)
  expect_identical(res$status, "error")
  # Two canonical endpoints were tried, but never the untrusted redirect.
  expect_length(e$urls, 2L)
  expect_false(any(grepl("169.254.169.254", e$urls, fixed = TRUE)))
  expect_match(res$error, "HTTPS", fixed = TRUE)
})

test_that("the same preflight rejects only the inaccessible row", {
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache))
  id <- "1A2b3C4d5E6f7G8h9I0jK1lM2n3O4p5Q6r"
  good <- paste0("https://drive.google.com/file/d/", id, "/view")
  good_bytes <- .f68d_resolve(good, cache, .f68d_transport(.f68d_png()))
  expect_identical(good_bytes$status, "ok")
  rows <- data.frame(imagen = c(good, "http://example.org/invalid.png"))
  for (modo in c("word", "imagen")) {
    els <- list(diseno_imagen("{{imagen}}", tipo = "imagen"))
    errores <- .prevalidar_urls_imagenes_lote(rows, modo, "imagen",
      c(imagen = "image"), els, cache)
    expect_equal(nrow(errores), 1L, info = modo)
    expect_identical(errores$fila[[1L]], 2L)
    expect_match(errores$mensaje[[1L]], "HTTPS", fixed = TRUE)
  }
  # Render and batch use exactly the same verified file, not a second URL.
  ruta <- .ruta_imagen_word(good, NULL, cache, allow_local_images = FALSE)
  expect_identical(ruta, good_bytes$local_path)
  elemento <- diseno_imagen("{{imagen}}", tipo = "imagen", x = 50, y = 50)
  edit <- .studio_objeto(elemento, list(imagen = good),
                         canvas_width = 600L, canvas_height = 400L,
                         cache_dir = cache)
  expect_null(edit$error)
  expect_true(startsWith(edit$src, "data:image/png;base64,"))
  fondo <- tempfile(fileext = ".png")
  on.exit(unlink(fondo), add = TRUE)
  magick::image_write(magick::image_blank(600, 400, "white"), fondo)
  preview <- renderizar_imagen(fondo, list(elemento), list(imagen = good),
    image_cache_dir = cache, allow_local_images = FALSE, preview = TRUE)
  expect_equal(magick::image_info(preview)$width[[1L]], 600L)
})


test_that("Certificate export keeps valid rows and reports the failing image row", {
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache))
  id <- "1A2b3C4d5E6f7G8h9I0jK1lM2n3O4p5Q6r"
  url <- paste0("https://drive.google.com/file/d/", id, "/view")
  resolved <- .f68d_resolve(url, cache, .f68d_transport(.f68d_png()))
  expect_identical(resolved$status, "ok")
  fondo <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(600, 350, "white"), fondo)
  on.exit(unlink(fondo), add = TRUE)
  directorio <- tempfile("qp_f68_drive_batch_")
  on.exit(unlink(c(directorio, paste0(directorio, ".zip")),
                 recursive = TRUE, force = TRUE), add = TRUE)
  datos <- data.frame(imagen = c(url, "http://example.org/not-an-image.png"),
                      nombre = c("Ana", "Sofia"))
  out <- generar_lote(datos, fondo, directorio, formatos = "png",
    elementos = list(diseno_imagen("{{imagen}}", tipo = "imagen", x = 50, y = 45)),
    image_cache_dir = cache, allow_local_images = FALSE, comprimir = TRUE,
    dpi = 72)
  expect_equal(length(out$archivos), 1L)
  expect_true(file.exists(out$archivos[[1L]]))
  expect_equal(nrow(out$errores), 1L)
  expect_identical(out$errores$fila[[1L]], 2L)
  expect_match(out$errores$mensaje[[1L]], "HTTPS", fixed = TRUE)
  expect_true(file.exists(out$zip))
  expect_equal(sum(grepl("\\.png$", zip::zip_list(out$zip)$filename)), 1L)
})

test_that("Word batch reuses cached Drive image and skips invalid remote row", {
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache))
  id <- "1A2b3C4d5E6f7G8h9I0jK1lM2n3O4p5Q6r"
  url <- paste0("https://drive.google.com/file/d/", id, "/view")
  expect_identical(.f68d_resolve(url, cache,
    .f68d_transport(.f68d_png()))$status, "ok")
  salida <- tempfile("qp_f68_drive_word_")
  on.exit(unlink(salida, recursive = TRUE, force = TRUE), add = TRUE)
  datos <- data.frame(nombre = c("Ana", "Sofia"),
                      foto = c(url, "http://example.org/invalid.png"))
  resultado <- generar_lote(datos,
    testthat::test_path("fixtures", "phase6_word_images.docx"),
    salida, formatos = "docx", render_as = c(foto = "image"),
    image_cache_dir = cache, allow_local_images = FALSE)
  expect_equal(length(resultado$archivos), 1L)
  expect_true(file.exists(resultado$archivos[[1L]]))
  expect_equal(nrow(resultado$errores), 1L)
  expect_equal(resultado$errores$fila[[1L]], 2L)
})
