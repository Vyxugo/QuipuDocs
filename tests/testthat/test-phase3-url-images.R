# Phase 3: resource resolution tests are offline and never call external hosts.

.make_fake_png <- function() {
  f <- tempfile(fileext = ".png")
  on.exit(unlink(f), add = TRUE)
  img <- magick::image_blank(width = 7L, height = 5L, color = "white")
  magick::image_write(img, path = f, format = "png")
  readBin(f, "raw", n = file.info(f)$size)
}

.fake_transport <- function(bytes, type = "image/png", status = 200L,
                            location = NULL, counter = NULL) {
  force(bytes); force(type); force(status); force(location); force(counter)
  function(url, archivo, host, ip, max_bytes, timeout) {
    if (!is.null(counter)) counter$n <- counter$n + 1L
    writeBin(bytes, archivo)
    list(status_code = status, type = type, location = location)
  }
}

.fake_dns <- function(host) "93.184.216.34"

.test_resolve_url <- function(url, cache, fetcher, dns = .fake_dns,
                              max_bytes = 10485760, max_redirects = 3L) {
  .resolver_imagen_url_impl(url, cache, max_bytes = max_bytes,
                           timeout = 15, max_redirects = max_redirects,
                           dns = dns, fetcher = fetcher)
}

test_that("heuristic classification requires no download and supports URL queries", {
  expect_identical(.tipo_url_imagen("https://example.org/photo.PNG?size=5"), "image_url")
  expect_identical(.tipo_url_imagen("https://example.org/photo.webp#v1"), "image_url")
  expect_identical(.tipo_url_imagen("https://example.org/page"), "web_url")
  expect_identical(.tipo_url_imagen("https://drive.google.com/file/d/abc/view"), "web_url") # malformed/short file ID
  expect_identical(.tipo_url_imagen(""), "empty")
  expect_identical(.tipo_url_imagen("not a url"), "text")
  expect_identical(.detectar_contenido_columna(rep("https://example.org/img.webp", 1000)), "image_url")
})

test_that("cache creation, resolution, cache hit and cleanup work offline", {
  cache <- crear_cache_imagenes()
  expect_true(dir.exists(cache))
  count <- new.env(parent = emptyenv()); count$n <- 0L
  transport <- .fake_transport(.make_fake_png(), counter = count)
  url <- "https://images.example.org/photo.png?sig=top-secret"
  a <- .test_resolve_url(url, cache, transport)
  expect_identical(a$status, "ok")
  expect_identical(a$mime, "image/png")
  expect_identical(a$width, 7L)
  expect_identical(a$height, 5L)
  expect_true(file.exists(a$local_path))
  expect_false(grepl("top-secret", paste(unlist(a), collapse = " "), fixed = TRUE))
  expect_null(a$cell)
  b <- .test_resolve_url(url, cache, transport)
  expect_identical(b$local_path, a$local_path)
  expect_identical(count$n, 1L)
  limpiar_cache_imagenes(cache)
  expect_false(dir.exists(cache))
})

test_that("non-images, mismatched MIME and oversized responses fail closed", {
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache))
  bytes <- .make_fake_png()
  good_url <- "https://images.example.org/p.png"
  wrong <- .test_resolve_url(good_url, cache, .fake_transport(bytes, "text/html"))
  expect_identical(wrong$status, "error")
  expect_match(wrong$error, "MIME")
  different <- .test_resolve_url(good_url, cache, .fake_transport(bytes, "image/jpeg"))
  expect_identical(different$status, "error")
  expect_match(different$error, "match")
  invalid <- .test_resolve_url(good_url, cache, .fake_transport(charToRaw("hello")))
  expect_identical(invalid$status, "error")
  expect_match(invalid$error, "match")
  over <- .test_resolve_url(good_url, cache, .fake_transport(c(bytes, raw(2000))),
                            max_bytes = 1024)
  expect_identical(over$status, "error")
  expect_match(over$error, "size limit")
})

test_that("missing URLs and untrusted URL schemes or networks are rejected", {
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache))
  trans <- .fake_transport(.make_fake_png())
  expect_identical(.test_resolve_url(NA_character_, cache, trans)$status, "missing")
  for (url in c("http://example.org/photo.jpg", "file:///etc/passwd",
                "https://127.0.0.1/p.png", "https://localhost/p.png",
                "https://example.org:8443/p.png", "https://me@example.org/p.png",
                "https://metadata.google.internal/p.png")) {
    res <- .test_resolve_url(url, cache, trans)
    expect_identical(res$status, "error", info = url)
    expect_null(res$local_path)
  }
  expect_false(.ipv4_publica("127.0.0.1"))
  expect_false(.ipv4_publica("169.254.169.254"))
  expect_false(.ipv4_publica("10.1.2.3"))
  expect_false(.ipv4_publica("192.168.5.3"))
  expect_false(.ipv4_publica("172.20.1.2"))
  expect_false(.ipv4_publica("100.64.0.1"))
  expect_false(.ipv4_publica("203.0.113.2"))
  expect_true(.ipv4_publica("8.8.8.8"))
  bad_dns <- .test_resolve_url("https://example.org/p.png", cache, trans,
                               dns = function(host) "127.0.0.1")
  expect_identical(bad_dns$status, "error")
  expect_match(bad_dns$error, "blocked")
})

test_that("redirects are independently validated and limited", {
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache))
  png <- .make_fake_png()
  e <- new.env(parent = emptyenv()); e$n <- 0L
  transport <- function(url, archivo, host, ip, max_bytes, timeout) {
    e$n <- e$n + 1L
    if (e$n == 1L) {
      writeBin(charToRaw("redirect"), archivo)
      return(list(status_code = 302L, type = "text/plain", location = "/actual.png"))
    }
    writeBin(png, archivo)
    list(status_code = 200L, type = "image/png", location = NULL)
  }
  result <- .test_resolve_url("https://example.org/photo", cache, transport)
  expect_identical(result$status, "ok")
  expect_identical(e$n, 2L)
  # Different input key means cached result does not hide redirect validation.
  redirect_bad <- .test_resolve_url("https://example.org/other", cache,
                   .fake_transport(raw(), status = 302L,
                                   location = "http://localhost/private"))
  expect_identical(redirect_bad$status, "error")
  expect_match(redirect_bad$error, "HTTPS")
  limit <- .test_resolve_url("https://example.org/third", cache,
                  .fake_transport(raw(), status = 302L, location = "/loop"),
                  max_redirects = 0L)
  expect_identical(limit$status, "error")
  expect_match(limit$error, "redirect")
})

test_that("cache cleaner cannot delete arbitrary user directories", {
  folder <- tempfile(); dir.create(folder)
  on.exit(unlink(folder, recursive = TRUE), add = TRUE)
  expect_error(limpiar_cache_imagenes(folder), "Invalid Chasqui")
  expect_true(dir.exists(folder))
})

test_that("real JPEG bytes resolve with correct dimensions", {
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache))
  imagen <- magick::image_blank(width = 9L, height = 6L, color = "white")
  f <- tempfile(fileext = ".jpg")
  on.exit(unlink(f), add = TRUE)
  magick::image_write(imagen, path = f, format = "jpeg")
  jpeg <- readBin(f, "raw", n = file.info(f)$size)
  recurso <- .test_resolve_url("https://images.example.org/photo.jpg", cache,
                              .fake_transport(jpeg, "image/jpeg"))
  expect_identical(recurso$status, "ok", info = recurso$error)
  expect_identical(recurso$mime, "image/jpeg")
  expect_identical(recurso$width, 9L)
  expect_identical(recurso$height, 6L)
})

test_that("JPEG segment reader handles APP markers without rewinding", {
  # A minimal JPEG header with an APP segment and a valid SOF. The complete
  # image decoder is deliberately tested separately with real JPEG bytes.
  jpg <- as.raw(c(255, 216, 255, 224, 0, 6, 1, 2, 3, 4,
                  255, 192, 0, 17, 8, 0, 6, 0, 9))
  f <- tempfile(fileext = ".jpg")
  on.exit(unlink(f), add = TRUE)
  writeBin(jpg, f)
  expect_identical(.dimensionar_imagen(f, "image/jpeg"),
                   c(width = 9L, height = 6L))
  writeBin(as.raw(c(255, 216, 255, 224, 0, 9, 1, 2)), f)
  expect_error(.dimensionar_imagen(f, "image/jpeg"), "JPEG dimensions")
})

test_that("WebP images are supported when ImageMagick has a WebP delegate", {
  skip_if(!isTRUE(magick::magick_config()$webp))
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache))
  imagen <- magick::image_blank(width = 11L, height = 8L, color = "white")
  f <- tempfile(fileext = ".webp")
  on.exit(unlink(f), add = TRUE)
  magick::image_write(imagen, path = f, format = "webp")
  webp <- readBin(f, "raw", n = file.info(f)$size)
  recurso <- .test_resolve_url("https://images.example.org/photo.webp", cache,
                              .fake_transport(webp, "image/webp"))
  expect_identical(recurso$status, "ok")
  expect_identical(recurso$mime, "image/webp")
  expect_identical(recurso$width, 11L)
  expect_identical(recurso$height, 8L)
})
