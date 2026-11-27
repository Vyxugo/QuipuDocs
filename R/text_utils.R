# Return a fallback for NULL, empty, or scalar NA values.
`%||%` <- function(value, fallback) {
  if (is.null(value) || length(value) == 0L ||
      (length(value) == 1L && is.na(value))) {
    return(fallback)
  }
  value
}

.field_pattern <- "\\{\\{\\s*([^{}]+?)\\s*\\}\\}"

#' Normalize a template field name
#'
#' Converts text to lowercase snake_case, removing Spanish accents and
#' replacing non-alphanumeric sequences with underscores. This normalization
#' allows a column such as `Institución` to match `{{institucion}}`.
#'
#' @param x A character vector of field or column names.
#' @return A character vector containing normalized names.
#' @export
#' @examples
#' normalize_field_name(c("Institución", "Cargo del firmante"))
normalize_field_name <- function(x) {
  x <- as.character(x)
  x <- chartr(
    "\u00e1\u00e9\u00ed\u00f3\u00fa\u00fc\u00f1\u00c1\u00c9\u00cd\u00d3\u00da\u00dc\u00d1",
    "aeiouunAEIOUUN",
    x
  )
  x <- tolower(trimws(x))
  x <- gsub("[^a-z0-9]+", "_", x)
  gsub("^_+|_+$", "", x)
}

#' Format dates in English or Spanish
#'
#' Formats dates without relying on the operating system's locale. English
#' uses `October 13, 2026` or `10/13/2026`; Spanish uses
#' `13 de octubre de 2026` or `13/10/2026`.
#'
#' @param x A `Date`, `POSIXt`, or character vector of ISO dates (`YYYY-MM-DD`).
#' @param style Either `"long"` (default) or `"short"`.
#' @param language Either `"en"` (default) or `"es"`.
#' @return A character vector. Missing dates become empty strings.
#' @export
#' @examples
#' format_date(as.Date("2026-10-13"))
#' format_date("2026-10-13", language = "es")
#' format_date("2026-10-13", style = "short", language = "es")
format_date <- function(x, style = "long", language = "en") {
  if (!is.character(style) || length(style) != 1L ||
      is.na(style) || !(style %in% c("long", "short"))) {
    abort_quipu("errors.invalid_date_style")
  }
  if (!is.character(language) || length(language) != 1L ||
      is.na(language) || !(language %in% c("en", "es"))) {
    abort_quipu("errors.invalid_language")
  }

  if (inherits(x, "Date") || inherits(x, "POSIXt")) {
    dates <- as.Date(x)
  } else if (is.character(x)) {
    dates <- suppressWarnings(as.Date(x, format = "%Y-%m-%d"))
    is_iso <- grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", x)
    invalid <- !is.na(x) & nzchar(x) & (!is_iso | is.na(dates))
    if (any(invalid)) {
      abort_quipu("errors.invalid_iso_date")
    }
  } else {
    abort_quipu("errors.invalid_date_input")
  }

  if (length(dates) == 0L) {
    return(character())
  }

  if (style == "short") {
    date_format <- if (language == "es") "%d/%m/%Y" else "%m/%d/%Y"
    result <- base::format(dates, date_format)
  } else {
    months <- if (language == "es") {
      c(
        "enero", "febrero", "marzo", "abril", "mayo", "junio",
        "julio", "agosto", "septiembre", "octubre", "noviembre",
        "diciembre"
      )
    } else {
      month.name
    }

    day <- as.integer(base::format(dates, "%d"))
    month <- months[as.integer(base::format(dates, "%m"))]
    year <- base::format(dates, "%Y")

    result <- if (language == "es") {
      paste0(day, " de ", month, " de ", year)
    } else {
      paste0(month, " ", day, ", ", year)
    }
  }

  result[is.na(dates)] <- ""
  unname(result)
}

#' Extract fields from a text template
#'
#' Finds placeholders surrounded by double braces, such as `{{full_name}}`.
#' Names are normalized, repeated fields are returned once, and the original
#' order of appearance is preserved.
#'
#' @param text A character vector containing template text.
#' @return A character vector of unique normalized field names.
#' @export
#' @examples
#' extract_text_fields("Hello {{Name}}, from {{Institution}}.")
extract_text_fields <- function(text) {
  text <- as.character(text)
  text <- text[!is.na(text)]

  if (length(text) == 0L) {
    return(character())
  }

  matches <- regmatches(text, gregexpr(.field_pattern, text, perl = TRUE))
  tokens <- unlist(matches, use.names = FALSE)

  if (length(tokens) == 0L) {
    return(character())
  }

  field_names <- normalize_field_name(
    sub(.field_pattern, "\\1", tokens, perl = TRUE)
  )
  unique(field_names[nzchar(field_names)])
}

#' Replace fields in a text template
#'
#' Replaces each `{{field}}` placeholder with its matching named value.
#' Field names are normalized before matching. Missing and `NA` values
#' become empty strings; other replacement text is inserted literally.
#'
#' @param text A character vector containing template text.
#' @param values A named list or named atomic vector of scalar values.
#' @return A character vector of completed text.
#' @export
#' @examples
#' fill_text_template("Hello {{Name}}!", list(name = "Ana"))
fill_text_template <- function(text, values) {
  text <- as.character(text)
  values <- as.list(values)

  if (length(values) > 0L) {
    value_names <- names(values)
    if (is.null(value_names) || anyNA(value_names) ||
        any(!nzchar(trimws(value_names)))) {
      abort_quipu("errors.unnamed_values")
    }

    names(values) <- normalize_field_name(value_names)
    if (anyDuplicated(names(values))) {
      abort_quipu("errors.duplicate_values")
    }
  }

  resolve_value <- function(field) {
    if (!nzchar(field) || !(field %in% names(values))) {
      return("")
    }

    value <- values[[field]]
    if (is.null(value) || length(value) == 0L) {
      return("")
    }
    if (length(value) != 1L) {
      abort_quipu("errors.non_scalar_value")
    }
    if (is.na(value)) {
      return("")
    }
    as.character(value)
  }

  vapply(text, function(template) {
    if (is.na(template)) {
      return(NA_character_)
    }

    positions <- gregexpr(.field_pattern, template, perl = TRUE)
    tokens <- regmatches(template, positions)[[1L]]
    if (length(tokens) == 0L) {
      return(template)
    }

    fields <- normalize_field_name(
      sub(.field_pattern, "\\1", tokens, perl = TRUE)
    )
    replacements <- vapply(fields, resolve_value, character(1),
                           USE.NAMES = FALSE)
    regmatches(template, positions) <- list(replacements)
    template
  }, character(1), USE.NAMES = FALSE)
}

# Sanitize text for use as a cross-platform file name without an extension.
sanitize_filename <- function(x, max_length = 90L) {
  if (!is.numeric(max_length) || length(max_length) != 1L ||
      is.na(max_length) || !is.finite(max_length) ||
      max_length < 1L || max_length != floor(max_length)) {
    abort_quipu("errors.invalid_max_length")
  }

  x <- as.character(x)
  x[is.na(x)] <- ""
  x <- gsub("[\\\\/:*?\"<>|\r\n\t]+", " ", x)
  x <- gsub("[[:space:]]+", "_", trimws(x))
  x <- gsub("_+", "_", x)
  x <- gsub("^[. ]+|[. ]+$", "", x)
  x <- substr(x, 1L, max_length)
  x <- sub("[. ]+$", "", x)
  x[!nzchar(x)] <- substr("document", 1L, max_length)

  reserved <- grepl(
    "^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])($|\\.)",
    x, ignore.case = TRUE
  )
  x[reserved] <- paste0(
    "_", substr(x[reserved], 1L, max(0L, max_length - 1L))
  )
  x
}

# Make file-name stems unique, including names with existing suffixes.
make_unique_names <- function(x) {
  x <- as.character(x)
  result <- character(length(x))
  used <- new.env(parent = emptyenv(), hash = TRUE)

  for (i in seq_along(x)) {
    base_name <- x[[i]]
    if (is.na(base_name) || !nzchar(base_name)) {
      base_name <- "document"
    }

    candidate <- base_name
    suffix <- 1L
    while (exists(tolower(candidate), envir = used, inherits = FALSE)) {
      suffix <- suffix + 1L
      candidate <- paste0(base_name, "_", suffix)
    }

    assign(tolower(candidate), TRUE, envir = used)
    result[[i]] <- candidate
  }

  result
}

#' Access the example files included with Quipu
#'
#' Returns the installation path of the example templates, or copies them to
#' a selected directory. Copying can overwrite files with matching names.
#'
#' @param destination An optional destination directory. If `NULL`, the
#'   installed examples directory is returned without copying files.
#' @return The example directory path. A copied destination is returned
#'   invisibly.
#' @export
#' @examples
#' quipu_examples()
quipu_examples <- function(destination = NULL) {
  source_dir <- system.file("templates", package = "QuipuDocs")
  if (!nzchar(source_dir) || !dir.exists(source_dir)) {
    abort_quipu("errors.examples_not_found")
  }

  if (is.null(destination)) {
    return(source_dir)
  }

  if (!is.character(destination) || length(destination) != 1L ||
      is.na(destination) || !nzchar(trimws(destination))) {
    abort_quipu("errors.invalid_example_destination")
  }

  dir.create(destination, showWarnings = FALSE, recursive = TRUE)
  if (!dir.exists(destination)) {
    abort_quipu("errors.example_destination_failed")
  }

  source_files <- list.files(source_dir, full.names = TRUE)
  if (length(source_files) == 0L) {
    abort_quipu("errors.examples_empty")
  }

  copied <- file.copy(source_files, destination, overwrite = TRUE,
                      recursive = TRUE)
  if (!all(copied)) {
    abort_quipu("errors.examples_copy_failed")
  }

  invisible(normalizePath(destination, winslash = "/", mustWork = TRUE))
}
