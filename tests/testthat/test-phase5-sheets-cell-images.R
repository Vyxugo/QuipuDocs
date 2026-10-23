# Phase 5 tests are offline; no Google credentials or Internet access required.

.phase5_url <- "https://docs.google.com/spreadsheets/d/1234567890abcdefghi/edit"
.phase5_token <- function() "phase5_test_oauth_access_token_12345"
.phase5_result <- function() list(sheet = "Hoja 1", lastRow = 5L,
  lastColumn = 7L, images = list(
    list(cell = "G4", row = 4L, column = 7L, kind = "image_formula"),
    list(cell = "G2", row = 2L, column = 7L, kind = "cell_image"),
    list(cell = "G3", row = 3L, column = 7L, kind = "cell_image")))
.phase5_deploy <- "1234567890abcdef1234567890abcdef"

.phase5_png <- function() {
  f <- tempfile(fileext = ".png")
  on.exit(unlink(f), add = TRUE)
  magick::image_write(magick::image_blank(11, 7, "red"), path = f, format = "png")
  readBin(f, what = "raw", n = as.integer(file.info(f)$size))
}

test_that("Sheets image index preserves exact cells with no media download", {
  calls <- character()
  mock <- function(deployment, method, params, bearer) {
    calls <<- c(calls, method)
    expect_identical(bearer, .phase5_token())
    expect_identical(params[[1]], "1234567890abcdefghi")
    .phase5_result()
  }
  result <- chasqui:::.sheets_index_impl(.phase5_url, "Hoja 1",
    .phase5_deploy, .phase5_token, transport = mock)
  expect_identical(result$cell, c("G2", "G3", "G4"))
  expect_identical(result$row, 2:4)
  expect_identical(result$column, rep(7L, 3L))
  expect_identical(result$kind, c("cell_image", "cell_image", "image_formula"))
  expect_identical(result$status, rep("available", 3L))
  expect_true(all(is.na(result$local_path)))
  expect_identical(attr(result, "sheets_last_row"), 5L)
  expect_identical(calls, "chasquiIndexCellImages")
})

test_that("Sheets bridge rejects malformed identifiers, duplicate cells and bad ranges", {
  mock <- function(...) .phase5_result()
  expect_error(chasqui:::.sheets_index_impl("http://127.0.0.1/sheets",
    1, .phase5_deploy, .phase5_token, transport = mock), "Invalid")
  expect_error(chasqui:::.sheets_index_impl(.phase5_url, 1,
    "bad", .phase5_token, transport = mock), "deployment")
  expect_error(chasqui:::.sheets_index_impl(.phase5_url, 1,
    .phase5_deploy, NULL, transport = mock), "token provider")
  wrong <- function(...) {
    r <- .phase5_result()
    r$images[[1]]$cell <- "G200"
    r
  }
  expect_error(chasqui:::.sheets_index_impl(.phase5_url, 1,
    .phase5_deploy, .phase5_token, transport = wrong), "image outside")
  duplicate <- function(...) {
    r <- .phase5_result()
    r$images[[2]] <- r$images[[1]]
    r
  }
  expect_error(chasqui:::.sheets_index_impl(.phase5_url, 1,
    .phase5_deploy, .phase5_token, transport = duplicate), "Duplicate")
  too_big <- function(...) {
    r <- .phase5_result(); r$lastRow <- 200000L; r
  }
  expect_error(chasqui:::.sheets_index_impl(.phase5_url, 1,
    .phase5_deploy, .phase5_token, transport = too_big), "scan limit")
})

test_that("Native CellImage binary is verified, decoded and cached on demand", {
  manifest <- chasqui:::.sheets_index_impl(.phase5_url, 1,
    .phase5_deploy, .phase5_token, transport = function(...) .phase5_result())
  cache <- crear_cache_imagenes()
  on.exit(limpiar_cache_imagenes(cache), add = TRUE)
  calls <- 0L
  mock <- function(deployment, method, params, bearer) {
    calls <<- calls + 1L
    expect_identical(method, "chasquiFetchCellImage")
    expect_identical(params[[3]], "G2")
    list(kind = "cell_image", mime = "image/png",
         base64 = jsonlite::base64_enc(.phase5_png()))
  }
  got <- chasqui:::.sheets_extract_impl(manifest[1, ], .phase5_url,
    .phase5_deploy, .phase5_token, cache, transport = mock)
  expect_identical(got$status, "ok")
  expect_identical(got$mime, "image/png")
  expect_identical(got$width, 11L)
  expect_identical(got$height, 7L)
  expect_true(file.exists(got$local_path))
  expect_identical(calls, 1L)
})

test_that("Google-hosted CellImage bytes are never trusted by filename or MIME", {
  manifest <- chasqui:::.sheets_index_impl(.phase5_url, 1,
    .phase5_deploy, .phase5_token, transport = function(...) .phase5_result())
  cache <- crear_cache_imagenes()
  on.exit(limpiar_cache_imagenes(cache), add = TRUE)
  bad <- function(...) list(kind = "cell_image", mime = "image/png",
                             base64 = jsonlite::base64_enc(charToRaw("not a png")))
  expect_error(chasqui:::.sheets_extract_impl(manifest[1, ], .phase5_url,
    .phase5_deploy, .phase5_token, cache, transport = bad), "MIME")
  huge <- function(...) list(kind = "cell_image", mime = "image/png",
                              base64 = paste(rep("A", 20000L), collapse = ""))
  expect_error(chasqui:::.sheets_extract_impl(manifest[1, ], .phase5_url,
    .phase5_deploy, .phase5_token, cache, transport = huge, max_bytes = 1024L),
    "oversized")
})

test_that("IMAGE formulas and native CellImages use different extraction paths", {
  manifest <- chasqui:::.sheets_index_impl(.phase5_url, 1,
    .phase5_deploy, .phase5_token, transport = function(...) .phase5_result())
  cache <- crear_cache_imagenes()
  on.exit(limpiar_cache_imagenes(cache), add = TRUE)
  # Formula result cannot be passed as a native byte blob.
  wrong <- function(...) list(kind = "cell_image", mime = "image/png",
                              base64 = jsonlite::base64_enc(.phase5_png()))
  expect_error(chasqui:::.sheets_extract_impl(manifest[3, ], .phase5_url,
    .phase5_deploy, .phase5_token, cache, transport = wrong), "Unsupported")
  malformed <- function(...) list(kind = "image_formula", url = "file:///tmp/a.png")
  expect_error(chasqui:::.sheets_extract_impl(manifest[3, ], .phase5_url,
    .phase5_deploy, .phase5_token, cache, transport = malformed),
    "HTTPS|URL|Only|protocol|valid|scheme")
})

test_that("The existing public Sheets reader has an opt-in bridge interface", {
  expect_true("sheets_images" %in% names(formals(leer_datos)))
  expect_identical(formals(leer_datos)$sheets_images, FALSE)
  expect_true(is.function(leer_imagenes_sheets))
})


test_that("Tabular values use the same per-user OAuth token and retain blank image rows", {
  index <- chasqui:::.sheets_index_impl(.phase5_url, 1, .phase5_deploy,
    .phase5_token, transport = function(...) .phase5_result())
  counts <- character()
  read_rows <- function(deployment, method, params, bearer) {
    counts <<- c(counts, method)
    expect_identical(bearer, .phase5_token())
    expect_identical(method, "chasquiReadCellTable")
    expect_identical(params[[3]], 1L)
    expect_identical(params[[4]], 5L)
    list(
      as.list(c("name", "other1", "other2", "other3", "other4", "other5", "image")),
      as.list(c("Ana", "", "", "", "", "", "")),
      as.list(rep("", 7L)),
      as.list(c("Luis", "", "", "", "", "", "")),
      as.list(rep("", 7L)))
  }
  tab <- chasqui:::.sheets_table_impl(.phase5_url, index, .phase5_deploy,
    .phase5_token, transport = read_rows)
  expect_identical(names(tab)[[1L]], "name")
  expect_identical(nrow(tab), 4L)
  expect_true(is.na(tab$name[[2L]]))
  expect_identical(tab$name[[3L]], "Luis")
  expect_identical(counts, "chasquiReadCellTable")
})
test_that("OAuth token validation supports long bounded tokens on Windows", {
  get_token <- chasqui:::.sheets_token
  expect_identical(get_token(.phase5_token), .phase5_token())
  expect_identical(get_token(function() paste(rep("A", 4096L), collapse = "")),
                   paste(rep("A", 4096L), collapse = ""))
  expect_error(get_token(function() "short"), "invalid access token")
  expect_error(get_token(function() paste(rep("A", 4097L), collapse = "")),
               "invalid access token")
  expect_error(get_token(function() "some token with spaces"),
               "invalid access token")
})
