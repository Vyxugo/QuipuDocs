# Validate column identifiers before normalizing names for template fields.
.validate_columns <- function(data) {
  if (!is.data.frame(data)) {
    abort_quipu("errors.data_not_table")
  }
  if (ncol(data) == 0L) {
    abort_quipu("errors.data_no_columns")
  }

  columns <- normalize_field_name(names(data))
  if (anyNA(columns) || any(!nzchar(columns))) {
    abort_quipu("errors.data_invalid_column_names")
  }

  duplicates <- unique(columns[duplicated(columns)])
  if (length(duplicates)) {
    abort_quipu("errors.data_duplicate_columns",
                paste(duplicates, collapse = ", "))
  }
  invisible(TRUE)
}

# Wrap external-reader failures without leaking paths or authentication details.
.data_read_safely <- function(expression, key) {
  tryCatch(
    withCallingHandlers(
      expression,
      warning = function(condition) {
        if (!inherits(condition, "quipu_condition")) {
          warn_quipu("warnings.data_external_warning")
          invokeRestart("muffleWarning")
        }
      }
    ),
    error = function(error) {
      if (inherits(error, "quipu_condition")) {
        stop(error)
      }
      abort_quipu(key)
    }
  )
}

# Preserve literal cell values and the original header spelling.
.data_as_text <- function(data) {
  if (!is.data.frame(data)) {
    abort_quipu("errors.data_not_table")
  }
  data[] <- lapply(data, function(column) {
    vapply(column, function(value) {
      if (is.null(value) || length(value) == 0L) {
        return(NA_character_)
      }
      value <- value[[1L]]
      if (length(value) != 1L) {
        abort_quipu("errors.data_invalid_cell")
      }
      if (is.na(value)) NA_character_ else as.character(value)
    }, character(1), USE.NAMES = FALSE)
  })
  data
}

# Drop blank records while retaining original spreadsheet row positions.
.data_nonempty_rows <- function(data) {
  if (nrow(data) == 0L) {
    return(logical())
  }
  vapply(seq_len(nrow(data)), function(index) {
    cells <- vapply(data[index, , drop = FALSE], function(column) {
      value <- column[[1L]]
      if (is.null(value) || length(value) == 0L) {
        return(FALSE)
      }
      if (length(value) != 1L) {
        abort_quipu("errors.data_invalid_cell")
      }
      !is.na(value) && nzchar(trimws(as.character(value)))
    }, logical(1))
    any(cells)
  }, logical(1))
}

# Detect the delimiter used in a CSV header without changing quoted values.
.data_csv_separator <- function(file, extension) {
  if (identical(extension, "tsv")) {
    return("\t")
  }
  header <- readLines(file, n = 1L, warn = FALSE, encoding = "UTF-8")
  if (!length(header)) {
    abort_quipu("errors.data_empty_source")
  }
  header <- sub("^\ufeff", "", header[[1L]])
  counts <- c(comma = 0L, semicolon = 0L, tab = 0L)
  inside_quotes <- FALSE
  for (symbol in strsplit(header, "", fixed = TRUE)[[1L]]) {
    if (identical(symbol, "\"")) {
      inside_quotes <- !inside_quotes
    } else if (!inside_quotes) {
      if (identical(symbol, ",")) counts[["comma"]] <- counts[["comma"]] + 1L
      if (identical(symbol, ";")) counts[["semicolon"]] <- counts[["semicolon"]] + 1L
      if (identical(symbol, "\t")) counts[["tab"]] <- counts[["tab"]] + 1L
    }
  }
  if (counts[["tab"]] > max(counts[["comma"]], counts[["semicolon"]])) {
    return("\t")
  }
  if (counts[["semicolon"]] > counts[["comma"]]) ";" else ","
}

# Load an Excel sheet with optional cell-image alignment and date detection.
.data_read_excel <- function(file, sheet, extension, language) {
  images <- NULL
  source_rows <- NULL
  range <- NULL

  if (extension %in% c("xlsx", "xlsm")) {
    images <- .data_read_safely(
      read_excel_cell_images(file, sheet = sheet),
      "errors.data_excel_image_index_failed"
    )
    if (nrow(images) > 0L) {
      range <- attr(images, "excel_range")
      first_row <- attr(images, "excel_header_row")
      last_row <- if (is.character(range) && length(range) == 1L &&
                      !is.na(range)) {
        suppressWarnings(as.integer(sub("^.*[A-Z]", "", range)))
      } else {
        NA_integer_
      }
      if (!is.numeric(first_row) || length(first_row) != 1L ||
          is.na(first_row) || !is.finite(first_row) ||
          is.na(last_row) || last_row <= first_row ||
          !is.character(range) || length(range) != 1L ||
          is.na(range) || !nzchar(range)) {
        abort_quipu("errors.data_excel_image_alignment_failed")
      }
      source_rows <- seq.int(as.integer(first_row) + 1L, last_row)
    }
  }

  read_sheet <- function(column_types = NULL) {
    arguments <- list(path = file, sheet = sheet)
    if (!is.null(column_types)) {
      arguments$col_types <- column_types
    }
    if (!is.null(range)) {
      arguments$range <- range
    }
    do.call(readxl::read_excel, arguments)
  }

  data <- .data_read_safely(
    read_sheet("text"), "errors.data_excel_read_failed"
  )
  data <- as.data.frame(data, stringsAsFactors = FALSE,
                        check.names = FALSE)

  # Infer true Excel dates separately so strings such as "0190" remain text.
  inferred <- .data_read_safely(
    suppressWarnings(suppressMessages(read_sheet())),
    "errors.data_excel_read_failed"
  )
  if (nrow(inferred) == nrow(data)) {
    for (column in seq_along(inferred)) {
      if (column <= ncol(data) &&
          inherits(inferred[[column]], c("Date", "POSIXt"))) {
        values <- format_date(as.Date(inferred[[column]]), language = language)
        values[!nzchar(values)] <- NA_character_
        data[[column]] <- values
      }
    }
  }

  list(data = data, images = images, source_rows = source_rows)
}

# Read a table and optional native cell-image index from one Google identity.
.data_read_sheets <- function(source, sheet, private, sheets_images,
                              sheets_deployment_id, sheets_token_provider,
                              sheets_token) {
  images <- NULL
  source_rows <- NULL

  if (sheets_images) {
    if (!is.character(sheets_deployment_id) ||
        length(sheets_deployment_id) != 1L ||
        is.na(sheets_deployment_id) ||
        !nzchar(trimws(sheets_deployment_id)) ||
        !is.function(sheets_token_provider)) {
      abort_quipu("errors.data_sheets_bridge_config")
    }
    images <- .data_read_safely(
      read_sheets_cell_images(
        source, sheet = sheet, deployment_id = sheets_deployment_id,
        token_provider = sheets_token_provider
      ),
      "errors.data_sheets_image_index_failed"
    )
    last_row <- attr(images, "sheets_last_row")
    if (!is.numeric(last_row) || length(last_row) != 1L ||
        is.na(last_row) || !is.finite(last_row) || last_row < 1L ||
        last_row != floor(last_row)) {
      abort_quipu("errors.data_sheets_image_alignment_failed")
    }
    source_rows <- if (last_row >= 2L) {
      seq.int(2L, as.integer(last_row))
    } else {
      integer()
    }
    data <- .data_read_safely(
      .sheets_table_impl(source, images, sheets_deployment_id,
                         sheets_token_provider),
      "errors.data_sheets_read_failed"
    )
  } else {
    .data_read_safely({
      if (private) {
        if (is.null(sheets_token)) {
          googlesheets4::gs4_auth(cache = gargle::gargle_oauth_cache())
        } else {
          googlesheets4::gs4_auth(
            token = sheets_token, scopes = "spreadsheets.readonly"
          )
        }
      } else {
        googlesheets4::gs4_deauth()
      }
    }, "errors.data_sheets_auth_failed")
    data <- .data_read_safely(
      googlesheets4::read_sheet(source, sheet = sheet, col_types = "c"),
      "errors.data_sheets_read_failed"
    )
  }

  data <- .data_read_safely(
    .data_as_text(as.data.frame(data, stringsAsFactors = FALSE,
                                check.names = FALSE)),
    "errors.data_sheets_read_failed"
  )
  list(data = data, images = images, source_rows = source_rows)
}

# Remove invalid headers and preserve image-only records and provenance.
.data_finalize <- function(data, images, source_rows, is_google, file = NULL) {
  names(data) <- trimws(names(data))
  keep_columns <- !is.na(names(data)) & nzchar(names(data)) &
    !grepl("^\\.\\.\\.[0-9]+$", names(data))
  original_column_positions <- which(keep_columns)
  data <- data[, keep_columns, drop = FALSE]
  .validate_columns(data)

  if (!is.null(images) && nrow(images) > 0L) {
    if (is.null(source_rows) || length(source_rows) != nrow(data)) {
      abort_quipu("errors.data_image_row_alignment_failed")
    }
    for (index in seq_len(nrow(images))) {
      row <- match(images$row[[index]], source_rows)
      column <- match(images$column[[index]], original_column_positions)
      if (!is.na(row) && !is.na(column)) {
        data[[column]][[row]] <- NA_character_
      }
    }
  }

  keep_rows <- .data_nonempty_rows(data)
  if (!is.null(images) && nrow(images) > 0L) {
    keep_rows[source_rows %in% images$row] <- TRUE
  }
  data <- data[keep_rows, , drop = FALSE]
  rownames(data) <- NULL

  if (!is.null(images) && nrow(images) > 0L) {
    kept_source_rows <- source_rows[keep_rows]
    images$data_row <- match(images$row, kept_source_rows)
    attr(data, "quipu_embedded_images") <- images
    if (is_google) {
      attr(data, "quipu_sheets_rows") <- kept_source_rows
    } else {
      attr(data, "quipu_excel_rows") <- kept_source_rows
      attr(data, "quipu_excel_file") <- normalizePath(
        file, winslash = "/", mustWork = TRUE
      )
    }
  }
  data
}

#' Read data from Excel, CSV, TSV or Google Sheets
#'
#' Loads one record per document, preserving literal text and leading zeros.
#' True Excel date cells are formatted using `language`; other cell values
#' are not translated. Empty rows are removed, except those containing
#' embedded in-cell images. Such images are indexed, not downloaded.
#'
#' Native Google Sheets cell images require an optional Apps Script bridge.
#' The standard Shiny workflow reads public HTTPS image URLs as text.
#'
#' @param source A local Excel, CSV or TSV path, or a Google Sheets URL.
#' @param sheet Sheet name or one-based position (default `1`).
#' @param private Whether the Google Sheet requires authorization.
#' @param original_filename Original name of an extensionless Shiny upload.
#' @param sheets_images Enable experimental native Sheets cell-image indexing.
#' @param sheets_deployment_id Apps Script API deployment ID.
#' @param sheets_token_provider Per-user OAuth token provider for the bridge.
#' @param sheets_token Previously authorized private Google Sheets token.
#' @param language Date language, either `"en"` or `"es"`.
#' @return A `data.frame` with one row per document. Embedded-image metadata
#'   is attached using `quipu_*` attributes when present.
#' @export
#' @examples
#' table <- data.frame(name = c("Ana", "Luis"), code = c("001", "002"))
#' csv <- tempfile(fileext = ".csv")
#' utils::write.csv(table, csv, row.names = FALSE)
#' read_data(csv)
read_data <- function(source, sheet = 1, private = FALSE,
                      original_filename = NULL, sheets_images = FALSE,
                      sheets_deployment_id = NULL,
                      sheets_token_provider = NULL, sheets_token = NULL,
                      language = "en") {
  if (!is.character(source) || length(source) != 1L ||
      is.na(source) || !nzchar(trimws(source))) {
    abort_quipu("errors.data_source_required")
  }
  if (!is.numeric(sheet) && !is.character(sheet)) {
    abort_quipu("errors.data_invalid_sheet")
  }
  if (length(sheet) != 1L || is.na(sheet) ||
      (is.numeric(sheet) && (!is.finite(sheet) || sheet < 1L ||
                             sheet != floor(sheet)))) {
    abort_quipu("errors.data_invalid_sheet")
  }
  if (is.character(sheet) && !nzchar(trimws(sheet))) {
    sheet <- 1L
  }
  if (!is.logical(private) || length(private) != 1L || is.na(private) ||
      !is.logical(sheets_images) || length(sheets_images) != 1L ||
      is.na(sheets_images)) {
    abort_quipu("errors.data_invalid_options")
  }
  if (!is.character(language) || length(language) != 1L ||
      is.na(language) || !(language %in% c("en", "es"))) {
    abort_quipu("errors.invalid_language")
  }

  is_google <- grepl("^https?://docs\\.google\\.com/spreadsheets(?:/|$)",
                     source, ignore.case = TRUE, perl = TRUE)
  if (is_google) {
    result <- .data_read_sheets(
      source, sheet, private, sheets_images,
      sheets_deployment_id, sheets_token_provider, sheets_token
    )
    return(.data_finalize(result$data, result$images,
                          result$source_rows, is_google = TRUE))
  }

  if (!file.exists(source) || dir.exists(source)) {
    abort_quipu("errors.data_file_not_found")
  }
  if (!is.null(original_filename) &&
      (!is.character(original_filename) ||
       length(original_filename) != 1L || is.na(original_filename) ||
       !nzchar(trimws(original_filename)))) {
    abort_quipu("errors.data_invalid_original_filename")
  }
  filename <- if (is.null(original_filename)) source else original_filename
  extension <- tolower(tools::file_ext(filename))
  if (!(extension %in% c("csv", "txt", "tsv", "xlsx", "xls", "xlsm"))) {
    abort_quipu("errors.data_unsupported_format")
  }

  file <- source
  if (extension %in% c("xlsx", "xls", "xlsm") &&
      tolower(tools::file_ext(source)) != extension) {
    file <- tempfile("quipu_excel_", fileext = paste0(".", extension))
    on.exit(unlink(file), add = TRUE)
    if (!isTRUE(file.copy(source, file))) {
      abort_quipu("errors.data_excel_prepare_failed")
    }
  }

  if (extension %in% c("csv", "txt", "tsv")) {
    data <- .data_read_safely({
      separator <- .data_csv_separator(file, extension)
      utils::read.csv(
        file, sep = separator, colClasses = "character",
        check.names = FALSE, fileEncoding = "UTF-8-BOM",
        na.strings = "", strip.white = FALSE
      )
    }, "errors.data_text_read_failed")
    result <- list(data = data, images = NULL, source_rows = NULL)
  } else {
    result <- .data_read_excel(file, sheet, extension, language)
  }

  # The upload's original path remains accessible after the reader's
  # extension-corrected temporary copy has been removed.
  .data_finalize(result$data, result$images, result$source_rows,
                 is_google = FALSE, file = source)
}

#' Validate table columns against template fields
#'
#' Field names are compared after normalization. Automatic fields `hoy`
#' and `n` do not require source columns; they are template identifiers.
#'
#' @param data A `data.frame` of document values.
#' @param fields A character vector of template fields.
#' @return A list containing `ok`, `missing`, and `unused`.
#' @export
#' @examples
#' validate_data(data.frame(name = "Ana"), c("name", "city"))
validate_data <- function(data, fields) {
  .validate_columns(data)
  if (!is.character(fields) || anyNA(fields)) {
    abort_quipu("errors.data_invalid_fields")
  }
  normalized_fields <- normalize_field_name(fields)
  if (any(!nzchar(normalized_fields))) {
    abort_quipu("errors.data_invalid_fields")
  }
  normalized_fields <- setdiff(normalized_fields, c("hoy", "n"))
  columns <- normalize_field_name(names(data))
  missing <- setdiff(normalized_fields, columns)
  list(ok = length(missing) == 0L, missing = missing,
       unused = setdiff(columns, normalized_fields))
}

#' Get document values from one table row
#'
#' Returns normalized field names, blank strings for missing cells, and the
#' automatic template fields `hoy` (today's date) and `n` (row position).
#' Embedded-image references are attached separately to avoid replacing text.
#'
#' @param data A `data.frame` of document values.
#' @param index One-based row index.
#' @param language Date language, `"en"` or `"es"`.
#' @return A named list of scalar character values.
#' @export
#' @examples
#' row_values(data.frame(name = "Ana"), 1, language = "es")
row_values <- function(data, index, language = "en") {
  .validate_columns(data)
  if (!is.numeric(index) || length(index) != 1L || is.na(index) ||
      !is.finite(index) || index != floor(index) ||
      index < 1L || index > nrow(data)) {
    abort_quipu("errors.data_invalid_row_index")
  }
  if (!is.character(language) || length(language) != 1L ||
      is.na(language) || !(language %in% c("en", "es"))) {
    abort_quipu("errors.invalid_language")
  }

  values <- as.list(data[as.integer(index), , drop = FALSE])
  names(values) <- normalize_field_name(names(values))
  values <- lapply(values, function(value) {
    if (is.null(value) || length(value) == 0L) {
      return("")
    }
    value <- value[[1L]]
    if (length(value) != 1L) {
      abort_quipu("errors.data_invalid_cell")
    }
    if (inherits(value, c("Date", "POSIXt"))) {
      return(format_date(value, language = language))
    }
    if (is.na(value)) "" else trimws(as.character(value))
  })

  references <- attr(data, "quipu_image_refs")
  if (is.data.frame(references) && nrow(references) > 0L) {
    selected <- references[
      !is.na(references$data_row) & references$data_row == index,
      , drop = FALSE
    ]
    if (nrow(selected) > 0L) {
      xlsx_file <- attr(data, "quipu_excel_file")
      refs_by_field <- lapply(seq_len(nrow(selected)), function(i) {
        reference <- as.list(selected[i, , drop = FALSE])
        if (identical(reference$source, "excel")) {
          reference$xlsx_file <- xlsx_file
        }
        reference
      })
      names(refs_by_field) <- as.character(selected$field)
      attr(values, "quipu_image_refs") <- refs_by_field
    }
  }
  values$hoy <- format_date(Sys.Date(), language = language)
  values$n <- as.character(index)
  values
}

#' Create an empty Excel input template
#'
#' Creates an `.xlsx` file with a column for each requested template field.
#' The automatic fields `hoy` and `n` are excluded.
#'
#' @param fields Column names to include.
#' @param file Output path ending in `.xlsx`.
#' @param rows Number of empty rows (1 to 10000).
#' @return The output path, invisibly.
#' @export
#' @examples
#' \dontrun{
#' create_excel_template(c("name", "role"), tempfile(fileext = ".xlsx"))
#' }
create_excel_template <- function(fields, file, rows = 3L) {
  if (!is.character(fields) || anyNA(fields) ||
      any(!nzchar(trimws(fields)))) {
    abort_quipu("errors.data_invalid_fields")
  }
  fields <- fields[!(normalize_field_name(fields) %in% c("hoy", "n"))]
  if (!length(fields)) {
    fields <- "name"
  }
  if (anyDuplicated(normalize_field_name(fields))) {
    abort_quipu("errors.data_duplicate_template_fields")
  }
  if (!is.character(file) || length(file) != 1L || is.na(file) ||
      !nzchar(trimws(file)) ||
      !grepl("\\.xlsx$", file, ignore.case = TRUE)) {
    abort_quipu("errors.data_invalid_excel_destination")
  }
  if (!is.numeric(rows) || length(rows) != 1L || is.na(rows) ||
      !is.finite(rows) || rows != floor(rows) ||
      rows < 1L || rows > 10000L) {
    abort_quipu("errors.data_invalid_template_rows")
  }

  output <- as.data.frame(
    matrix("", nrow = as.integer(rows), ncol = length(fields)),
    stringsAsFactors = FALSE, check.names = FALSE
  )
  names(output) <- fields
  .data_read_safely(
    writexl::write_xlsx(output, file),
    "errors.data_excel_template_write_failed"
  )
  invisible(file)
}

#' Parse a pasted tab-separated table
#'
#' Assumes the first nonempty line contains headers and keeps values as text.
#' Blank data rows are removed; column names must be unambiguous.
#'
#' @param text Text copied from Excel or Google Sheets, with tab separators.
#' @return A `data.frame` with text columns.
#' @export
#' @examples
#' parse_table_text("name\trole\nAna\tManager")
parse_table_text <- function(text) {
  if (!is.character(text) || length(text) != 1L || is.na(text) ||
      !nzchar(trimws(text))) {
    abort_quipu("errors.data_paste_required")
  }
  data <- .data_read_safely(
    utils::read.delim(
      text = text, colClasses = "character", check.names = FALSE,
      na.strings = "", quote = "", strip.white = TRUE
    ),
    "errors.data_paste_read_failed"
  )
  .validate_columns(data)
  keep_rows <- .data_nonempty_rows(data)
  data <- data[keep_rows, , drop = FALSE]
  rownames(data) <- NULL
  data
}

# Keep image provenance aligned when Shiny selects a subset of rows.
.filter_image_data <- function(data, rows) {
  if (is.null(data) || is.null(rows)) {
    return(data)
  }
  .validate_columns(data)
  if (is.logical(rows)) {
    if (length(rows) != nrow(data) || anyNA(rows)) {
      abort_quipu("errors.data_invalid_row_selection")
    }
    indices <- which(rows)
  } else if (is.numeric(rows)) {
    if (anyNA(rows) || any(!is.finite(rows)) ||
        any(rows != floor(rows)) ||
        any(rows < 1L) || any(rows > nrow(data))) {
      abort_quipu("errors.data_invalid_row_selection")
    }
    indices <- as.integer(rows)
  } else {
    abort_quipu("errors.data_invalid_row_selection")
  }

  result <- data[indices, , drop = FALSE]
  rownames(result) <- NULL
  embedded <- attr(data, "quipu_embedded_images")
  mapped <- attr(data, "quipu_image_refs")

  # Expand data-row references for repeated selections instead of using match().
  remap <- function(references) {
    if (!is.data.frame(references) || !nrow(references)) {
      return(references)
    }
    if (!length(indices)) {
      return(references[FALSE, , drop = FALSE])
    }
    pieces <- lapply(seq_along(indices), function(position) {
      subset <- references[
        !is.na(references$data_row) &
          references$data_row == indices[[position]], , drop = FALSE
      ]
      if (nrow(subset)) {
        subset$data_row <- as.integer(position)
      }
      subset
    })
    do.call(rbind, pieces)
  }

  if (is.data.frame(embedded)) {
    attr(result, "quipu_embedded_images") <- remap(embedded)
  }
  if (is.data.frame(mapped)) {
    attr(result, "quipu_image_refs") <- remap(mapped)
  }
  for (attribute in c("quipu_excel_file", "quipu_excel_rows",
                      "quipu_sheets_rows")) {
    metadata <- attr(data, attribute)
    if (!is.null(metadata)) {
      attr(result, attribute) <- if (attribute == "quipu_excel_file") {
        metadata
      } else {
        metadata[indices]
      }
    }
  }
  result
}
