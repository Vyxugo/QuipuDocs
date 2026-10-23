# Phase 5: Google Sheets in-cell images through a per-user Apps Script API
# executable. The ordinary Sheets API does not expose CellImage bytes. The
# bridge is optional, explicitly authorized, and never uses an owner-run public
# endpoint or stores OAuth tokens / temporary Google content URLs.

.sheets_id <- function(url) {
  if (!is.character(url) || length(url) != 1L || is.na(url))
    stop("A Google Sheets URL or spreadsheet ID is required.", call. = FALSE)
  x <- trimws(url)
  if (grepl("^https://docs\\.google\\.com/spreadsheets/d/", x))
    x <- sub("^https://docs\\.google\\.com/spreadsheets/d/([^/?#]+).*$", "\\1", x)
  if (!grepl("^[A-Za-z0-9_-]{15,200}$", x))
    stop("Invalid Google Sheets URL or spreadsheet ID.", call. = FALSE)
  x
}

.sheets_deployment <- function(x) {
  if (!is.character(x) || length(x) != 1L || is.na(x) ||
      !grepl("^[A-Za-z0-9_-]{15,220}$", x))
    stop("A valid Apps Script API deployment ID is required.", call. = FALSE)
  x
}

# An explicit per-user provider prevents silently sharing a server owner's
# Google account across web users. The provider must return an access token and
# refresh it independently; it is never written to files or error messages.
.sheets_token <- function(provider) {
  if (!is.function(provider))
    stop("A per-user Google OAuth token provider is required for cell images.", call. = FALSE)
  token <- provider()
  if (!is.character(token) || length(token) != 1L || is.na(token) ||
      !grepl("^[A-Za-z0-9_.~+/-]{10,4096}$", token, perl = TRUE))
    stop("The Google OAuth token provider returned an invalid access token.", call. = FALSE)
  token
}

.sheets_script_transport <- function(deployment_id, method, params, bearer,
                                     timeout = 40L, max_response = 10000000L) {
  url <- paste0("https://script.googleapis.com/v1/scripts/",
                .sheets_deployment(deployment_id), ":run")
  body <- jsonlite::toJSON(list(`function` = method, parameters = params,
                                 devMode = FALSE), auto_unbox = TRUE, null = "null")
  h <- curl::new_handle()
  curl::handle_setopt(h, post = TRUE, postfields = body,
                       timeout = as.integer(timeout), followlocation = FALSE)
  curl::handle_setheaders(h, "Content-Type" = "application/json",
                          "Authorization" = paste("Bearer", bearer))
  chunks <- list(); received <- 0L
  response <- tryCatch(curl::curl_fetch_stream(url, function(chunk) {
    received <<- received + length(chunk)
    if (received > max_response) stop("The Google API response is too large.", call. = FALSE)
    chunks[[length(chunks) + 1L]] <<- chunk
  }, handle = h), error = function(e) NULL)
  if (is.null(response))
    stop("The Google Apps Script API request could not be completed.", call. = FALSE)
  if (!identical(as.integer(response$status_code), 200L))
    stop(sprintf("Google Apps Script API returned HTTP %d.", response$status_code), call. = FALSE)
  data <- if (length(chunks)) do.call(c, chunks) else raw()
  parsed <- tryCatch(jsonlite::fromJSON(rawToChar(data), simplifyVector = FALSE),
                     error = function(e) NULL)
  if (!is.list(parsed) || !is.null(parsed$error) || !is.null(parsed$response$executionError) ||
      !is.null(parsed$errorDetails) || is.null(parsed$response$result))
    stop("The Google Apps Script execution failed or returned invalid data.", call. = FALSE)
  parsed$response$result
}

.sheets_bridge_call <- function(deployment_id, method, params, token_provider,
                                transport = .sheets_script_transport) {
  .sheets_deployment(deployment_id)
  bearer <- .sheets_token(token_provider)
  transport(deployment_id, method, params, bearer)
}

.sheets_manifest_empty <- function() {
  data.frame(source = character(), sheet = character(), cell = character(),
             row = integer(), column = integer(), resource_id = character(),
             media_part = character(), mime = character(), local_path = character(),
             width = integer(), height = integer(), status = character(),
             error = character(), kind = character(), stringsAsFactors = FALSE)
}

# Validated values are returned separately, not as content URLs. This allows
# secure mapping even when a cell contains a native Google CellImage.
.sheets_index_impl <- function(url, hoja, deployment_id, token_provider,
                               transport = .sheets_script_transport, max_cells = 600000L) {
  id <- .sheets_id(url)
  if (!((is.character(hoja) && length(hoja) == 1L && !is.na(hoja) && nzchar(hoja)) ||
        (is.numeric(hoja) && length(hoja) == 1L && !is.na(hoja) && hoja >= 1 && hoja == as.integer(hoja))))
    stop("Invalid Google Sheets tab name or index.", call. = FALSE)
  if (!is.numeric(max_cells) || length(max_cells) != 1L || is.na(max_cells) ||
      max_cells < 1 || max_cells > 1000000)
    stop("Invalid Google Sheets scan limit.", call. = FALSE)
  result <- .sheets_bridge_call(deployment_id, "chasquiIndexCellImages",
    list(id, hoja, as.integer(max_cells)), token_provider, transport)
  if (!is.list(result) || !is.character(result$sheet) ||
      length(result$sheet) != 1L || !nzchar(result$sheet) ||
      !is.numeric(result$lastRow) || !is.numeric(result$lastColumn) ||
      length(result$lastRow) != 1L || length(result$lastColumn) != 1L ||
      is.null(result$images) || !is.list(result$images))
    stop("Invalid Google Sheets image index response.", call. = FALSE)
  last_row <- as.integer(result$lastRow)
  last_col <- as.integer(result$lastColumn)
  if (is.na(last_row) || is.na(last_col) || last_row < 1L || last_col < 1L ||
      as.double(last_row) * last_col > max_cells)
    stop("Google Sheets image index exceeds the scan limit.", call. = FALSE)
  out <- .sheets_manifest_empty()
  for (entry in result$images) {
    if (!is.list(entry) || !is.character(entry$cell) ||
        length(entry$cell) != 1L || !grepl("^[A-Z]+[0-9]+$", entry$cell) ||
        !is.numeric(entry$row) || !is.numeric(entry$column) ||
        length(entry$row) != 1L || length(entry$column) != 1L ||
        !is.character(entry$kind) || length(entry$kind) != 1L ||
        !entry$kind %in% c("cell_image", "image_formula"))
      stop("Invalid Google Sheets cell image reference.", call. = FALSE)
    r <- as.integer(entry$row); col <- as.integer(entry$column)
    if (is.na(r) || is.na(col) || r < 2L || r > last_row ||
        col < 1L || col > last_col ||
        !identical(entry$cell, paste0(.xlsx_columna_letras(col), r)))
      stop("Google Sheets returned an image outside the data range.", call. = FALSE)
    item <- data.frame(source = "sheets", sheet = result$sheet, cell = entry$cell,
                       row = r, column = col,
                       resource_id = paste0(id, ":", result$sheet, "!", entry$cell),
                       media_part = NA_character_, mime = NA_character_,
                       local_path = NA_character_, width = NA_integer_,
                       height = NA_integer_, status = "available",
                       error = NA_character_, kind = entry$kind,
                       stringsAsFactors = FALSE)
    out <- rbind(out, item)
  }
  if (anyDuplicated(out$cell)) stop("Duplicate Google Sheets image cell.", call. = FALSE)
  if (nrow(out)) out <- out[order(out$row, out$column), , drop = FALSE]
  rownames(out) <- NULL
  attr(out, "sheets_last_row") <- last_row
  attr(out, "sheets_last_column") <- last_col
  attr(out, "sheets_name") <- result$sheet
  out
}

.sheets_extract_impl <- function(item, url, deployment_id, token_provider,
                                 cache_dir, transport = .sheets_script_transport,
                                 max_bytes = 4000000L) {
  .comprobar_cache_imagenes(cache_dir)
  if (!is.numeric(max_bytes) || length(max_bytes) != 1L || is.na(max_bytes) ||
      max_bytes < 1024 || max_bytes > 4000000)
    stop("Invalid Google Sheets image size limit.", call. = FALSE)
  # The cache ID never includes OAuth credentials or transient URLs. Cached
  # images are only shared within the caller-owned private cache directory.
  id <- paste0(gsub("[^A-Za-z0-9_-]", "_", item$resource_id), "_", item$kind)
  if (nchar(id) > 190L) id <- substr(id, nchar(id) - 189L, nchar(id))
  # Permission is checked by the API on every call, including cache hits.
  result <- .sheets_bridge_call(deployment_id, "chasquiFetchCellImage",
    list(.sheets_id(url), item$sheet, item$cell, as.integer(max_bytes)),
    token_provider, transport)
  if (!is.list(result) || !is.character(result$kind) || length(result$kind) != 1L)
    stop("Invalid Google Sheets image response.", call. = FALSE)
  if (identical(result$kind, "image_formula")) {
    if (!identical(item$kind, "image_formula") || !is.character(result$url) ||
        length(result$url) != 1L)
      stop("The Google Sheets IMAGE formula is invalid.", call. = FALSE)
    # Reuse the hardened HTTPS URL reader, including DNS/SSRF checks.
    image <- resolver_imagen_url(result$url, cache_dir = cache_dir, max_bytes = max_bytes)
    if (!identical(image$status, "ok")) stop(image$error %||% "IMAGE formula could not be downloaded.", call. = FALSE)
    return(list(mime = image$mime, local_path = image$local_path,
                width = image$width, height = image$height, status = "ok",
                error = NA_character_))
  }
  if (!identical(result$kind, "cell_image") || !identical(item$kind, "cell_image") ||
      !is.character(result$base64) || length(result$base64) != 1L ||
      nchar(result$base64, type = "bytes") > ceiling(max_bytes * 4 / 3) + 8L ||
      !is.character(result$mime) || length(result$mime) != 1L ||
      !result$mime %in% c("image/png", "image/jpeg", "image/webp"))
    stop("Unsupported or oversized Google Sheets cell image.", call. = FALSE)
  raw <- tryCatch(jsonlite::base64_dec(result$base64), error = function(e) raw())
  if (!length(raw) || length(raw) > max_bytes)
    stop("Google Sheets image bytes are invalid or exceed the size limit.", call. = FALSE)
  ext <- switch(result$mime, "image/png" = "png", "image/jpeg" = "jpg", "image/webp" = "webp")
  target <- file.path(cache_dir, paste0(id, ".", ext))
  tmp <- tempfile(tmpdir = cache_dir); on.exit(unlink(tmp), add = TRUE)
  writeBin(raw, tmp)
  if (!identical(.tipo_imagen_firma(tmp), result$mime))
    stop("Google Sheets image MIME does not match its bytes.", call. = FALSE)
  d <- .dimensionar_imagen(tmp, result$mime)
  decoded <- tryCatch(magick::image_read(tmp), error = function(e) NULL)
  if (is.null(decoded)) stop("Google Sheets image could not be decoded.", call. = FALSE)
  info <- magick::image_info(decoded)
  if (nrow(info) != 1L || info$width[[1L]] != d[["width"]] ||
      info$height[[1L]] != d[["height"]])
    stop("Google Sheets image dimensions are inconsistent.", call. = FALSE)
  if (!file.copy(tmp, target, overwrite = TRUE))
    stop("Could not cache the Google Sheets image.", call. = FALSE)
  list(mime = result$mime, local_path = target,
       width = unname(d[["width"]]), height = unname(d[["height"]]),
       status = "ok", error = NA_character_)
}


# Fetch cell display values through the SAME per-user API executable as the
# image index. This avoids cross-account leakage from googlesheets4's
# process-global authorization when Shiny serves several users.
.sheets_table_impl <- function(url, index, deployment_id, token_provider,
                               transport = .sheets_script_transport) {
  id <- .sheets_id(url)
  nr <- attr(index, "sheets_last_row")
  nc <- attr(index, "sheets_last_column")
  sheet <- attr(index, "sheets_name")
  if (is.null(nr) || is.null(nc) || is.null(sheet) || nr < 1L || nc < 1L)
    stop("A validated Google Sheets image index is required.", call. = FALSE)
  data <- matrix(NA_character_, nrow = nr, ncol = nc)
  for (start in seq.int(1L, nr, by = 200L)) {
    count <- min(200L, nr - start + 1L)
    chunk <- .sheets_bridge_call(deployment_id, "chasquiReadCellTable",
      list(id, sheet, start, count, nc), token_provider, transport)
    if (!is.list(chunk) || length(chunk) != count)
      stop("Google Sheets returned an incomplete row range.", call. = FALSE)
    for (i in seq_len(count)) {
      row <- chunk[[i]]
      if (!is.list(row) || length(row) != nc ||
          !all(vapply(row, function(x) is.character(x) && length(x) == 1L,
                       logical(1L))))
        stop("Google Sheets returned an invalid cell value.", call. = FALSE)
      data[start + i - 1L, ] <- unlist(row, use.names = FALSE)
    }
  }
  hdr <- trimws(data[1L, ])
  if (any(!nzchar(hdr))) stop("Google Sheets has empty column headers.", call. = FALSE)
  tab <- as.data.frame(data[-1L, , drop = FALSE], stringsAsFactors = FALSE,
                       check.names = FALSE)
  names(tab) <- hdr
  tab[tab == ""] <- NA_character_
  tab
}

#' Inspect native Google Sheets cell images and IMAGE formulas (experimental)
#'
#' **Experimental, not supported by the public Chasqui Shiny workflow.**
#' For Google Sheets use direct HTTPS image URLs stored as cell text instead.
#' This retained API needs a separately configured Apps Script executable and
#' has not passed a live OAuth integration test.
#'
#' Uses a deployed Apps Script API executable with **per-user OAuth**. The
#' deployment is installed once by the administrator, not by every end user.
#' The Google Sheets REST API alone cannot retrieve native CellImage bytes.
#' Indexing returns only cells and types (no temporary Google content URLs).
#' Extraction is optional and downloads only when requested. The API executable
#' must run with the **calling user's** permissions, never as a public owner-run
#' web app. OAuth tokens are supplied by the caller and never persisted.
#'
#' @param url Google spreadsheet URL or ID.
#' @param hoja Sheet name or 1-based sheet index.
#' @param deployment_id Apps Script API executable **deployment** ID.
#' @param token_provider Function returning a fresh OAuth access token for the
#'   calling user, from an appropriately configured Google OAuth client.
#' @param extraer Extract and validate image bytes on demand.
#' @param cache_dir Cache from `crear_cache_imagenes()`, required if extracting.
#' @param max_cells Maximum spreadsheet cells to scan (up to 1 million).
#' @param max_bytes Maximum bytes per extracted image (up to 4 MB).
#' @return A data.frame with source, sheet, cell, row, column, resource_id,
#'   mime, local_path, dimensions, status and kind. Includes `sheets_last_row`
#'   and `sheets_last_column` attributes for stable row alignment.
#' @export
leer_imagenes_sheets <- function(url, hoja = 1, deployment_id,
                                 token_provider, extraer = FALSE,
                                 cache_dir = NULL, max_cells = 600000L,
                                 max_bytes = 4000000L) {
  if (isTRUE(extraer)) .comprobar_cache_imagenes(cache_dir)
  result <- .sheets_index_impl(url, hoja, deployment_id, token_provider,
                               max_cells = max_cells)
  if (isTRUE(extraer) && nrow(result)) {
    for (k in seq_len(nrow(result))) {
      extracted <- tryCatch(.sheets_extract_impl(result[k, ], url,
        deployment_id, token_provider, cache_dir, max_bytes = max_bytes),
        error = function(e) list(status = "error", error = conditionMessage(e)))
      for (field in names(extracted)) result[[field]][[k]] <- extracted[[field]]
    }
  }
  result
}
