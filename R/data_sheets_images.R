# Access Google Sheets cell images through a per-user Apps Script API executable.
# OAuth tokens and temporary Google content URLs are never persisted.

.sheets_spreadsheet_id <- function(url) {
  if (!is.character(url) || length(url) != 1L || is.na(url)) {
    abort_quipu("errors.sheets_invalid_spreadsheet_id")
  }

  value <- trimws(url)
  if (startsWith(value, "https://docs.google.com/spreadsheets/d/")) {
    value <- sub(
      "^https://docs\\.google\\.com/spreadsheets/d/([^/?#]+).*$",
      "\\1", value
    )
  }
  if (!grepl("^[A-Za-z0-9_-]{15,200}$", value)) {
    abort_quipu("errors.sheets_invalid_spreadsheet_id")
  }
  value
}

.sheets_deployment_id <- function(deployment_id) {
  if (!is.character(deployment_id) || length(deployment_id) != 1L ||
      is.na(deployment_id) ||
      !grepl("^[A-Za-z0-9_-]{15,220}$", deployment_id)) {
    abort_quipu("errors.sheets_invalid_deployment_id")
  }
  deployment_id
}

.sheets_auth_token <- function(token_provider) {
  if (!is.function(token_provider)) {
    abort_quipu("errors.sheets_token_provider_required")
  }

  token <- tryCatch(
    token_provider(),
    error = function(error) abort_quipu("errors.sheets_token_provider_failed")
  )
  if (!is.character(token) || length(token) != 1L || is.na(token) ||
      !grepl("^[A-Za-z0-9_.~+/-]{10,4096}$", token, perl = TRUE)) {
    abort_quipu("errors.sheets_invalid_token")
  }
  token
}

.sheets_integer_limit <- function(value, minimum, maximum, key) {
  if (!is.numeric(value) || length(value) != 1L || is.na(value) ||
      !is.finite(value) || value < minimum || value > maximum ||
      value != floor(value)) {
    abort_quipu(key)
  }
  as.integer(value)
}

.sheets_validate_sheet <- function(sheet) {
  is_name <- is.character(sheet) && length(sheet) == 1L &&
    !is.na(sheet) && nzchar(trimws(sheet))
  is_index <- is.numeric(sheet) && length(sheet) == 1L &&
    !is.na(sheet) && is.finite(sheet) && sheet >= 1 &&
    sheet <= .Machine$integer.max && sheet == floor(sheet)
  if (!is_name && !is_index) {
    abort_quipu("errors.sheets_invalid_sheet")
  }
  if (is_index) as.integer(sheet) else sheet
}

# Read a bounded API response without following redirects or exposing tokens.
.sheets_script_transport <- function(deployment_id, method, params, bearer,
                                     timeout = 40L, max_response = 10000000L) {
  deployment_id <- .sheets_deployment_id(deployment_id)
  if (!is.character(method) || length(method) != 1L || is.na(method) ||
      !(method %in% c("quipuIndexCellImages", "quipuFetchCellImage",
                      "quipuReadCellTable")) ||
      !is.list(params) || !is.character(bearer) ||
      length(bearer) != 1L || is.na(bearer) || !nzchar(bearer)) {
    abort_quipu("errors.sheets_invalid_request")
  }
  timeout <- .sheets_integer_limit(
    timeout, 1L, 120L, "errors.sheets_invalid_transport_limit"
  )
  max_response <- .sheets_integer_limit(
    max_response, 1024L, 20000000L,
    "errors.sheets_invalid_transport_limit"
  )

  url <- paste0(
    "https://script.googleapis.com/v1/scripts/", deployment_id, ":run"
  )
  body <- jsonlite::toJSON(
    list(`function` = method, parameters = params, devMode = FALSE),
    auto_unbox = TRUE, null = "null"
  )
  handle <- curl::new_handle()
  curl::handle_setopt(
    handle, post = TRUE, postfields = body, timeout = timeout,
    connecttimeout = min(timeout, 15L), followlocation = FALSE
  )
  curl::handle_setheaders(
    handle, "Content-Type" = "application/json",
    "Authorization" = paste("Bearer", bearer)
  )

  chunks <- list()
  received <- 0
  response <- tryCatch(
    curl::curl_fetch_stream(
      url,
      function(chunk) {
        received <<- received + length(chunk)
        if (received > max_response) {
          abort_quipu("errors.sheets_response_too_large")
        }
        chunks[[length(chunks) + 1L]] <<- chunk
      },
      handle = handle
    ),
    error = function(error) {
      if (inherits(error, "quipu_condition")) stop(error)
      abort_quipu("errors.sheets_request_failed")
    }
  )
  if (!identical(as.integer(response$status_code), 200L)) {
    abort_quipu("errors.sheets_http_failure")
  }

  payload <- if (length(chunks)) do.call(c, chunks) else raw()
  parsed <- tryCatch(
    jsonlite::fromJSON(rawToChar(payload), simplifyVector = FALSE),
    error = function(error) NULL
  )
  if (!is.list(parsed) || !is.null(parsed$error) ||
      !is.null(parsed$errorDetails) || !is.list(parsed$response) ||
      !is.null(parsed$response$executionError) ||
      is.null(parsed$response$result)) {
    abort_quipu("errors.sheets_invalid_response")
  }
  parsed$response$result
}

.sheets_bridge_call <- function(deployment_id, method, params, token_provider,
                                transport = .sheets_script_transport) {
  deployment_id <- .sheets_deployment_id(deployment_id)
  if (!is.function(transport)) {
    abort_quipu("errors.sheets_invalid_request")
  }
  bearer <- .sheets_auth_token(token_provider)
  tryCatch(
    transport(deployment_id, method, params, bearer),
    error = function(error) {
      if (inherits(error, "quipu_condition")) stop(error)
      abort_quipu("errors.sheets_request_failed")
    }
  )
}

.sheets_empty_manifest <- function() {
  data.frame(
    source = character(), sheet = character(), cell = character(),
    row = integer(), column = integer(), resource_id = character(),
    media_part = character(), mime = character(), local_path = character(),
    width = integer(), height = integer(), status = character(),
    error = character(), error_key = character(), kind = character(),
    stringsAsFactors = FALSE
  )
}

# Validate the exact cell coordinates supplied by the Apps Script index.
.sheets_index_impl <- function(url, sheet, deployment_id, token_provider,
                               transport = .sheets_script_transport,
                               max_cells = 600000L) {
  spreadsheet_id <- .sheets_spreadsheet_id(url)
  sheet <- .sheets_validate_sheet(sheet)
  max_cells <- .sheets_integer_limit(
    max_cells, 1L, 1000000L, "errors.sheets_invalid_scan_limit"
  )
  result <- .sheets_bridge_call(
    deployment_id, "quipuIndexCellImages",
    list(spreadsheet_id, sheet, max_cells), token_provider, transport
  )
  if (!is.list(result) || !is.character(result$sheet) ||
      length(result$sheet) != 1L || is.na(result$sheet) ||
      !nzchar(trimws(result$sheet)) ||
      !is.numeric(result$lastRow) || length(result$lastRow) != 1L ||
      !is.numeric(result$lastColumn) || length(result$lastColumn) != 1L ||
      is.null(result$images) || !is.list(result$images)) {
    abort_quipu("errors.sheets_invalid_index")
  }

  last_row <- .sheets_integer_limit(
    result$lastRow, 1L, 1000000L, "errors.sheets_invalid_index"
  )
  last_col <- .sheets_integer_limit(
    result$lastColumn, 1L, 1000000L, "errors.sheets_invalid_index"
  )
  if (as.double(last_row) * last_col > max_cells) {
    abort_quipu("errors.sheets_scan_limit_exceeded")
  }
  if (length(result$images) > max_cells) {
    abort_quipu("errors.sheets_invalid_index")
  }

  records <- vector("list", length(result$images))
  for (index in seq_along(result$images)) {
    entry <- result$images[[index]]
    if (!is.list(entry) || !is.character(entry$cell) ||
        length(entry$cell) != 1L || is.na(entry$cell) ||
        !grepl("^[A-Z]+[1-9][0-9]*$", entry$cell) ||
        !is.numeric(entry$row) || length(entry$row) != 1L ||
        !is.numeric(entry$column) || length(entry$column) != 1L ||
        !is.character(entry$kind) || length(entry$kind) != 1L ||
        is.na(entry$kind) ||
        !(entry$kind %in% c("cell_image", "image_formula"))) {
      abort_quipu("errors.sheets_invalid_cell_reference")
    }
    row <- .sheets_integer_limit(
      entry$row, 2L, last_row, "errors.sheets_invalid_cell_reference"
    )
    column <- .sheets_integer_limit(
      entry$column, 1L, last_col, "errors.sheets_invalid_cell_reference"
    )
    if (!identical(entry$cell, paste0(.xlsx_column_letters(column), row))) {
      abort_quipu("errors.sheets_cell_outside_range")
    }

    records[[index]] <- data.frame(
      source = "sheets", sheet = result$sheet, cell = entry$cell,
      row = row, column = column,
      resource_id = paste0(spreadsheet_id, ":", result$sheet, "!", entry$cell),
      media_part = NA_character_, mime = NA_character_,
      local_path = NA_character_, width = NA_integer_, height = NA_integer_,
      status = "available", error = NA_character_,
      error_key = NA_character_, kind = entry$kind,
      stringsAsFactors = FALSE
    )
  }
  output <- if (length(records)) do.call(rbind, records) else
    .sheets_empty_manifest()
  if (anyDuplicated(output$cell)) {
    abort_quipu("errors.sheets_duplicate_cell")
  }
  if (nrow(output)) {
    output <- output[order(output$row, output$column), , drop = FALSE]
  }
  rownames(output) <- NULL
  attr(output, "sheets_last_row") <- last_row
  attr(output, "sheets_last_column") <- last_col
  attr(output, "sheets_name") <- result$sheet
  output
}

# Check a single image delivered to the caller's private cache.
.sheets_extract_impl <- function(item, url, deployment_id, token_provider,
                                 cache_dir,
                                 transport = .sheets_script_transport,
                                 max_bytes = 4000000L,
                                 language = "en") {
  language <- .validate_quipu_language(language)
  .validate_image_cache(cache_dir)
  max_bytes <- .sheets_integer_limit(
    max_bytes, 1024L, 4000000L, "errors.sheets_invalid_image_limit"
  )
  if (!is.data.frame(item) || nrow(item) != 1L ||
      !all(c("resource_id", "sheet", "cell", "kind") %in% names(item)) ||
      anyNA(item[, c("resource_id", "sheet", "cell", "kind")])) {
    abort_quipu("errors.sheets_invalid_cell_reference")
  }
  if (!is.character(item$resource_id) ||
      !is.character(item$sheet) || !is.character(item$cell) ||
      !is.character(item$kind) ||
      !nzchar(item$resource_id[[1L]]) ||
      !nzchar(item$sheet[[1L]]) ||
      !grepl("^[A-Z]+[1-9][0-9]*$", item$cell[[1L]]) ||
      !(item$kind[[1L]] %in% c("cell_image", "image_formula"))) {
    abort_quipu("errors.sheets_invalid_cell_reference")
  }

  result <- .sheets_bridge_call(
    deployment_id, "quipuFetchCellImage",
    list(.sheets_spreadsheet_id(url), item$sheet[[1L]],
         item$cell[[1L]], max_bytes),
    token_provider, transport
  )
  if (!is.list(result) || !is.character(result$kind) ||
      length(result$kind) != 1L || is.na(result$kind)) {
    abort_quipu("errors.sheets_invalid_image_response")
  }

  if (identical(result$kind, "image_formula")) {
    if (!identical(item$kind[[1L]], "image_formula") ||
        !is.character(result$url) || length(result$url) != 1L ||
        is.na(result$url)) {
      abort_quipu("errors.sheets_invalid_image_formula")
    }
    resource <- resolve_image_url(
      result$url, cache_dir = cache_dir, max_bytes = max_bytes,
      language = language
    )
    if (!identical(resource$status, "ok")) {
      if (is.character(resource$error_key) &&
          length(resource$error_key) == 1L &&
          !is.na(resource$error_key) && nzchar(resource$error_key) &&
          is.list(resource$error_parameters) &&
          length(resource$error_parameters) == 0L) {
        abort_quipu(resource$error_key)
      }
      abort_quipu("errors.sheets_image_formula_download_failed")
    }
    return(list(
      mime = resource$mime, local_path = resource$local_path,
      width = resource$width, height = resource$height,
      status = "ok", error = NA_character_, error_key = NA_character_
    ))
  }

  if (!identical(result$kind, "cell_image") ||
      !identical(item$kind[[1L]], "cell_image") ||
      !is.character(result$base64) || length(result$base64) != 1L ||
      is.na(result$base64) ||
      nchar(result$base64, type = "bytes") > ceiling(max_bytes * 4 / 3) + 8L ||
      !is.character(result$mime) || length(result$mime) != 1L ||
      is.na(result$mime) ||
      !(result$mime %in% c("image/png", "image/jpeg", "image/webp"))) {
    abort_quipu("errors.sheets_unsupported_image")
  }
  bytes <- tryCatch(
    jsonlite::base64_dec(result$base64),
    error = function(error) raw()
  )
  if (!length(bytes) || length(bytes) > max_bytes) {
    abort_quipu("errors.sheets_invalid_image_bytes")
  }

  extension <- switch(
    result$mime, "image/png" = "png", "image/jpeg" = "jpg",
    "image/webp" = "webp"
  )
  resource_hash <- tryCatch(
    .url_resource_id(paste0(item$resource_id[[1L]], ":", item$kind[[1L]])),
    error = function(error) abort_quipu("errors.sheets_image_cache_failed")
  )
  target <- tempfile(
    pattern = paste0("sheets_", resource_hash, "_"),
    tmpdir = cache_dir, fileext = paste0(".", extension)
  )
  temporary <- tempfile(pattern = "quipu_sheets_image_", tmpdir = cache_dir)
  on.exit(unlink(temporary), add = TRUE)
  tryCatch(
    writeBin(bytes, temporary),
    error = function(error) abort_quipu("errors.sheets_image_cache_failed")
  )
  if (!identical(.image_signature_type(temporary), result$mime)) {
    abort_quipu("errors.sheets_image_mime_mismatch")
  }
  dimensions <- .detect_image_dimensions(temporary, result$mime)
  decoded <- tryCatch(
    magick::image_read(temporary),
    error = function(error) NULL
  )
  if (is.null(decoded)) {
    abort_quipu("errors.sheets_image_decode_failed")
  }
  info <- tryCatch(
    magick::image_info(decoded),
    error = function(error) abort_quipu("errors.sheets_image_decode_failed")
  )
  if (nrow(info) != 1L ||
      info$width[[1L]] != dimensions[["width"]] ||
      info$height[[1L]] != dimensions[["height"]]) {
    abort_quipu("errors.sheets_image_dimensions_mismatch")
  }
  copied <- tryCatch(
    isTRUE(file.copy(temporary, target, overwrite = FALSE)),
    error = function(error) FALSE,
    warning = function(warning) FALSE
  )
  if (!copied) {
    abort_quipu("errors.sheets_image_cache_failed")
  }
  list(
    mime = result$mime, local_path = target,
    width = unname(dimensions[["width"]]),
    height = unname(dimensions[["height"]]),
    status = "ok", error = NA_character_, error_key = NA_character_
  )
}

# Read cell display values using the same OAuth identity as the image index.
.sheets_table_impl <- function(url, index, deployment_id, token_provider,
                               transport = .sheets_script_transport) {
  spreadsheet_id <- .sheets_spreadsheet_id(url)
  last_row <- attr(index, "sheets_last_row")
  last_col <- attr(index, "sheets_last_column")
  sheet <- attr(index, "sheets_name")
  if (!is.numeric(last_row) || length(last_row) != 1L || is.na(last_row) ||
      !is.finite(last_row) || last_row < 1L ||
      last_row != floor(last_row) ||
      !is.numeric(last_col) || length(last_col) != 1L ||
      is.na(last_col) || !is.finite(last_col) || last_col < 1L ||
      last_col != floor(last_col) ||
      as.double(last_row) * last_col > 1000000 ||
      !is.character(sheet) || length(sheet) != 1L ||
      is.na(sheet) || !nzchar(trimws(sheet))) {
    abort_quipu("errors.sheets_valid_index_required")
  }
  last_row <- as.integer(last_row)
  last_col <- as.integer(last_col)
  values <- matrix(NA_character_, nrow = last_row, ncol = last_col)
  batch_size <- max(1L, min(200L, floor(100000 / last_col)))

  for (first in seq.int(1L, last_row, by = batch_size)) {
    count <- min(batch_size, last_row - first + 1L)
    chunk <- .sheets_bridge_call(
      deployment_id, "quipuReadCellTable",
      list(spreadsheet_id, sheet, first, count, last_col),
      token_provider, transport
    )
    if (!is.list(chunk) || length(chunk) != count) {
      abort_quipu("errors.sheets_incomplete_table")
    }
    for (offset in seq_len(count)) {
      row <- chunk[[offset]]
      if (!is.list(row) || length(row) != last_col ||
          !all(vapply(row, function(value) {
            is.character(value) && length(value) == 1L && !is.na(value)
          }, logical(1L)))) {
        abort_quipu("errors.sheets_invalid_cell_value")
      }
      values[first + offset - 1L, ] <- unlist(row, use.names = FALSE)
    }
  }

  headers <- trimws(values[1L, ])
  if (anyNA(headers) || any(!nzchar(headers))) {
    abort_quipu("errors.sheets_empty_headers")
  }
  table <- as.data.frame(
    values[-1L, , drop = FALSE], stringsAsFactors = FALSE,
    check.names = FALSE
  )
  names(table) <- headers
  table[table == ""] <- NA_character_
  table
}

#' Read native Google Sheets cell images and IMAGE formulas (experimental)
#'
#' Uses a per-user Apps Script API executable. The caller supplies an OAuth
#' token provider; Quipu never persists credentials or temporary content URLs.
#' The spreadsheet index contains cell references but no image bytes. Set
#' `extract = TRUE` to download and validate image data on demand.
#'
#' This API is experimental and is not yet integrated with the public Shiny
#' workflow. For routine Google Sheets imports, direct HTTPS image URLs in
#' cells remain the supported path.
#'
#' @param url A Google Sheets URL or spreadsheet ID.
#' @param sheet A sheet name or a one-based sheet index.
#' @param deployment_id An Apps Script API executable deployment ID.
#' @param token_provider Function returning a fresh OAuth token for the caller.
#' @param extract Whether to download image bytes after indexing; default `FALSE`.
#' @param cache_dir A private cache from [create_image_cache()], required when
#'   `extract = TRUE`.
#' @param max_cells Maximum scanned cells, from 1 to 1,000,000.
#' @param max_bytes Maximum bytes per image, from 1,024 to 4,000,000.
#' @param language Either `"en"` (default) or `"es"`, used for per-row errors.
#' @return A data frame describing detected images, including `error_key` for
#'   retranslation and row-alignment attributes (`sheets_last_row`,
#'   `sheets_last_column`, and `sheets_name`).
#' @export
read_sheets_cell_images <- function(url, sheet = 1L, deployment_id,
                                    token_provider, extract = FALSE,
                                    cache_dir = NULL, max_cells = 600000L,
                                    max_bytes = 4000000L, language = "en") {
  language <- .validate_quipu_language(language)
  if (!is.logical(extract) || length(extract) != 1L || is.na(extract)) {
    abort_quipu("errors.sheets_invalid_extract_option")
  }
  if (extract) {
    .validate_image_cache(cache_dir)
  }
  max_bytes <- .sheets_integer_limit(
    max_bytes, 1024L, 4000000L, "errors.sheets_invalid_image_limit"
  )

  output <- .sheets_index_impl(
    url, sheet, deployment_id, token_provider, max_cells = max_cells
  )
  if (!extract || nrow(output) == 0L) {
    return(output)
  }

  for (index in seq_len(nrow(output))) {
    extracted <- tryCatch(
      .sheets_extract_impl(
        output[index, , drop = FALSE], url, deployment_id,
        token_provider, cache_dir, max_bytes = max_bytes,
        language = language
      ),
      error = function(error) {
        key <- if (inherits(error, "quipu_condition")) {
          error$key
        } else {
          "errors.sheets_image_extract_failed"
        }
        list(
          status = "error", error_key = key,
          error = if (inherits(error, "quipu_condition")) {
            format_quipu_condition(error, language = language)
          } else {
            translate_quipu(key, language = language)
          }
        )
      }
    )
    for (field in names(extracted)) {
      output[[field]][[index]] <- extracted[[field]]
    }
  }
  output
}
