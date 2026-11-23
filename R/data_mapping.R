# Map template fields to table columns, fixed values, or the current date.

.MANUAL_SOURCE <- "__manual__"

# Normalize and validate template field identifiers.
.mapping_fields <- function(fields) {
  if (!is.character(fields) || anyNA(fields)) {
    abort_quipu("errors.mapping_invalid_fields")
  }
  normalized <- normalize_field_name(fields)
  if (anyNA(normalized) || any(!nzchar(normalized))) {
    abort_quipu("errors.mapping_invalid_fields")
  }
  if (anyDuplicated(normalized)) {
    abort_quipu("errors.mapping_duplicate_fields")
  }
  normalized
}

# Validate the configuration's named mapping entries and their source types.
.validate_mapping_configuration <- function(mapping) {
  if (!is.list(mapping)) {
    abort_quipu("errors.mapping_invalid_configuration")
  }
  if (!length(mapping)) {
    return(list())
  }

  keys <- names(mapping)
  if (is.null(keys) || anyNA(keys) || any(!nzchar(trimws(keys)))) {
    abort_quipu("errors.mapping_unnamed_configuration")
  }
  normalized <- normalize_field_name(keys)
  if (anyNA(normalized) || any(!nzchar(normalized)) ||
      anyDuplicated(normalized)) {
    abort_quipu("errors.mapping_duplicate_configuration")
  }
  names(mapping) <- normalized

  for (field in names(mapping)) {
    entry <- mapping[[field]]
    if (!is.list(entry) || is.null(names(entry)) ||
        anyDuplicated(names(entry)) || is.null(entry$origin) ||
        !is.character(entry$origin) || length(entry$origin) != 1L ||
        is.na(entry$origin) ||
        !(entry$origin %in% c("column", "manual", "today"))) {
      abort_quipu("errors.mapping_invalid_origin")
    }
    if (!is.null(entry$value) &&
        (length(entry$value) != 1L || is.list(entry$value) ||
         !is.atomic(entry$value))) {
      abort_quipu("errors.mapping_invalid_value")
    }
    if (identical(entry$origin, "column") &&
        (!is.character(entry$value) || length(entry$value) != 1L ||
         is.na(entry$value) || !nzchar(trimws(entry$value)))) {
      abort_quipu("errors.mapping_invalid_column")
    }
    if (identical(entry$origin, "manual") && is.null(entry$value)) {
      entry$value <- ""
    }
    if (identical(entry$origin, "today")) {
      entry$value <- NULL
    }
    mapping[[field]] <- entry
  }
  mapping
}

# Validate output and input configuration paths without exposing their values.
.mapping_config_path <- function(file, must_exist = FALSE) {
  if (!is.character(file) || length(file) != 1L || is.na(file) ||
      !nzchar(trimws(file)) || dir.exists(file)) {
    abort_quipu("errors.mapping_invalid_config_path")
  }
  if (must_exist) {
    if (!file.exists(file) || isTRUE(file.info(file)$isdir)) {
      abort_quipu("errors.mapping_config_not_found")
    }
  } else if (!dir.exists(dirname(file))) {
    abort_quipu("errors.mapping_config_directory_missing")
  }
  file
}

#' Automatically match template fields with table columns
#'
#' Matches field and column names after normalization. For a `qr_*` field,
#' a matching link column is used when the field has no dedicated column.
#' Otherwise, the special value `"__manual__"` is returned. The match is
#' based on actual source column labels, which are never translated.
#'
#' @param fields Character vector of template field names.
#' @param columns Optional character vector of source column names.
#' @return Named character vector of source columns or `"__manual__"`.
#' @export
#' @examples
#' auto_map_fields(c("name", "qr_link"), c("Name", "link"))
auto_map_fields <- function(fields, columns = NULL) {
  fields <- .mapping_fields(fields)
  if (is.null(columns) || length(columns) == 0L) {
    return(stats::setNames(rep(.MANUAL_SOURCE, length(fields)), fields))
  }
  if (!is.character(columns) || anyNA(columns)) {
    abort_quipu("errors.mapping_invalid_columns")
  }
  normalized_columns <- normalize_field_name(columns)
  if (anyNA(normalized_columns) || any(!nzchar(normalized_columns))) {
    abort_quipu("errors.mapping_invalid_columns")
  }
  if (anyDuplicated(normalized_columns)) {
    abort_quipu("errors.mapping_duplicate_columns")
  }

  matches <- match(fields, normalized_columns)
  unmatched_qr <- which(is.na(matches) & is_qr_field(fields))
  for (index in unmatched_qr) {
    suffix <- sub("^qr_?", "", fields[[index]])
    candidates <- unique(c(
      suffix, "link", "links", "url", "web", "enlace", "enlaces",
      "vinculo", "vinculos"
    ))
    candidates <- candidates[nzchar(candidates)]
    candidate_matches <- match(candidates, normalized_columns)
    candidate_matches <- candidate_matches[!is.na(candidate_matches)]
    if (length(candidate_matches)) {
      matches[[index]] <- candidate_matches[[1L]]
    }
  }

  chosen <- rep(.MANUAL_SOURCE, length(fields))
  found <- !is.na(matches)
  chosen[found] <- columns[matches[found]]
  stats::setNames(chosen, fields)
}

#' Apply a field mapping to a data table
#'
#' Each mapping entry uses `origin = "column"`, `"manual"`, or `"today"`.
#' The column source uses `value` for its original column name; manual
#' sources use `value` for their fixed text. The special template fields
#' `hoy` and `n` are populated later by `row_values()`.
#'
#' If at least one field draws from a data column, one output row is created
#' for each source row. Otherwise, exactly one document row is created.
#' Unmapped source columns remain available for naming generated files.
#' Embedded cell-image references retain their source-row alignment.
#'
#' @param data Optional data frame, normally returned by `read_data()`.
#' @param fields Character vector of template field names.
#' @param mapping Named list of field mapping entries.
#' @param language Either `"en"` (default) or `"es"` for automatic dates.
#' @return Data frame with mapped fields, preserved source columns and
#'   `quipu_image_refs` metadata when applicable.
#' @export
#' @examples
#' data <- data.frame(Name = c("Ana", "Luis"), stringsAsFactors = FALSE)
#' mapping <- list(name = list(origin = "column", value = "Name"),
#'                 date = list(origin = "today"))
#' apply_field_mapping(data, c("name", "date"), mapping, language = "es")
apply_field_mapping <- function(data, fields, mapping, language = "en") {
  language <- .validate_quipu_language(language)
  if (!is.null(data)) {
    .validate_columns(data)
  }
  fields <- setdiff(.mapping_fields(fields), c("hoy", "n"))
  mapping <- .validate_mapping_configuration(mapping)
  has_data <- !is.null(data) && nrow(data) > 0L

  get_field_mapping <- function(field) {
    entry <- mapping[[field]]
    if (is.null(entry)) {
      return(list(origin = "manual", value = ""))
    }
    entry
  }

  uses_source_column <- function(field) {
    entry <- get_field_mapping(field)
    if (!identical(entry$origin, "column")) {
      return(FALSE)
    }
    if (!has_data) {
      abort_quipu("errors.mapping_column_without_rows")
    }
    if (!(entry$value %in% names(data))) {
      abort_quipu("errors.mapping_unknown_column")
    }
    TRUE
  }

  column_fields <- vapply(fields, uses_source_column, logical(1))
  output_rows <- if (any(column_fields)) nrow(data) else 1L
  mapped <- vector("list", length(fields))
  names(mapped) <- fields

  for (field in fields) {
    entry <- get_field_mapping(field)
    if (identical(entry$origin, "column")) {
      column <- data[[entry$value]]
      if (is.list(column) || !is.atomic(column)) {
        abort_quipu("errors.mapping_invalid_source_values")
      }
      mapped[[field]] <- if (inherits(column, c("Date", "POSIXt"))) {
        format_date(column, language = language)
      } else {
        as.character(column)
      }
    } else if (identical(entry$origin, "today")) {
      mapped[[field]] <- rep(
        format_date(Sys.Date(), language = language), output_rows
      )
    } else {
      value <- entry$value
      if (is.null(value) || (length(value) == 1L && is.na(value))) {
        value <- ""
      }
      mapped[[field]] <- rep(as.character(value), output_rows)
    }
  }

  if (!length(mapped)) {
    mapped[[".empty"]] <- rep("", output_rows)
  }
  result <- as.data.frame(mapped, stringsAsFactors = FALSE,
                          check.names = FALSE)

  if (has_data && nrow(data) == output_rows) {
    remaining <- data[,
      !(normalize_field_name(names(data)) %in% fields), drop = FALSE
    ]
    if (ncol(remaining)) {
      result <- cbind(result, remaining)
    }

    images <- attr(data, "quipu_embedded_images")
    if (is.data.frame(images) && nrow(images) > 0L &&
        all(c("column", "status", "data_row") %in% names(images))) {
      references <- list()
      for (field in fields[column_fields]) {
        source_column <- get_field_mapping(field)$value
        column_index <- match(source_column, names(data))
        selected <- images[
          !is.na(images$column) & images$column == column_index &
            !is.na(images$status) & images$status == "available" &
            !is.na(images$data_row) & images$data_row >= 1L &
            images$data_row <= output_rows, , drop = FALSE
        ]
        if (nrow(selected)) {
          selected$field <- field
          references[[length(references) + 1L]] <- selected
        }
      }
      if (length(references)) {
        attr(result, "quipu_image_refs") <- do.call(rbind, references)
        if (!is.null(attr(data, "quipu_excel_file"))) {
          attr(result, "quipu_excel_file") <- attr(data, "quipu_excel_file")
        }
      }
    }
  }

  rownames(result) <- NULL
  result
}

#' Save field mappings and certificate elements to JSON
#'
#' Saves a version 2 Quipu configuration with English identifiers:
#' `mapping`, `elements`, `origin`, and `value`. Earlier configuration
#' formats are intentionally unsupported during the project rebuild.
#'
#' @param mapping Named list of field mapping entries.
#' @param elements Optional list of certificate design elements.
#' @param file Destination JSON file path; the parent folder must exist.
#' @return `file`, invisibly.
#' @export
#' @examples
#' mapping <- list(name = list(origin = "manual", value = "Ana"))
#' path <- tempfile(fileext = ".json")
#' save_mapping_config(mapping, file = path)
save_mapping_config <- function(mapping, elements = list(), file) {
  file <- .mapping_config_path(file)
  mapping <- .validate_mapping_configuration(mapping)
  if (!is.list(elements)) {
    abort_quipu("errors.mapping_invalid_elements")
  }
  if (length(elements)) {
    elements <- .normalize_design_elements(elements)
  }

  payload <- list(version = 2L, mapping = mapping, elements = elements)
  temporary <- tempfile(".quipu_mapping_", tmpdir = dirname(file),
                        fileext = ".json")
  on.exit(unlink(temporary), add = TRUE)
  tryCatch(
    jsonlite::write_json(payload, temporary, auto_unbox = TRUE,
                         pretty = TRUE, null = "null"),
    error = function(error) abort_quipu("errors.mapping_config_write_failed"),
    warning = function(warning) abort_quipu("errors.mapping_config_write_failed")
  )
  if (!isTRUE(suppressWarnings(file.copy(temporary, file,
                                          overwrite = TRUE)))) {
    abort_quipu("errors.mapping_config_write_failed")
  }
  invisible(file)
}

#' Read a Quipu mapping configuration from JSON
#'
#' Loads version 2 mapping entries and restores design elements using the
#' element parsers from `certificate_design.R`. Does not accept legacy
#' configuration property names or source types.
#'
#' @param file Path of the JSON settings file.
#' @return A list containing `mapping` and `elements`.
#' @export
#' @examples
#' mapping <- list(name = list(origin = "manual", value = "Ana"))
#' path <- tempfile(fileext = ".json")
#' save_mapping_config(mapping, file = path)
#' read_mapping_config(path)
read_mapping_config <- function(file) {
  file <- .mapping_config_path(file, must_exist = TRUE)
  size <- file.info(file)$size
  if (is.na(size) || !is.finite(size) || size > 20000000) {
    abort_quipu("errors.mapping_config_too_large")
  }

  document <- tryCatch(
    jsonlite::read_json(file, simplifyVector = FALSE),
    error = function(error) abort_quipu("errors.mapping_config_read_failed"),
    warning = function(warning) abort_quipu("errors.mapping_config_read_failed")
  )
  if (!is.list(document) || !is.numeric(document$version) ||
      length(document$version) != 1L || is.na(document$version) ||
      document$version != 2L) {
    abort_quipu("errors.mapping_unsupported_version")
  }
  if (is.null(document$mapping) || is.null(document$elements)) {
    abort_quipu("errors.mapping_invalid_config_structure")
  }
  mapping <- .validate_mapping_configuration(document$mapping)
  elements <- document$elements
  if (!is.list(elements)) {
    abort_quipu("errors.mapping_invalid_elements")
  }
  if (length(elements)) {
    elements <- tryCatch({
      .normalize_design_elements(lapply(elements, .parse_design_element))
    }, error = function(error) {
      if (inherits(error, "quipu_condition")) stop(error)
      abort_quipu("errors.mapping_invalid_elements")
    })
  }
  list(mapping = mapping, elements = elements)
}
