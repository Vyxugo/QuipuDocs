# Validate worksheet metadata without loading spreadsheet records.

normalize_sheet_names <- function(sheet_names) {
  if (!is.character(sheet_names) || !length(sheet_names) ||
      anyNA(sheet_names) || any(!nzchar(trimws(sheet_names))) ||
      anyDuplicated(sheet_names)) {
    QuipuDocs::abort_quipu("errors.sheet_names_invalid")
  }
  sheet_names
}

list_excel_sheets <- function(path, filename,
                              list_sheets = readxl::excel_sheets) {
  if (!is.character(path) || length(path) != 1L || is.na(path) ||
      !nzchar(path) || !file.exists(path) || dir.exists(path)) {
    QuipuDocs::abort_quipu("errors.excel_file_missing")
  }
  if (!is.character(filename) || length(filename) != 1L ||
      is.na(filename) || !nzchar(filename) || !is.function(list_sheets)) {
    QuipuDocs::abort_quipu("errors.excel_extension_required")
  }
  extension <- tolower(tools::file_ext(filename))
  if (!(extension %in% c("xlsx", "xls", "xlsm"))) {
    QuipuDocs::abort_quipu("errors.excel_extension_required")
  }

  # Shiny uploads often have extensionless temporary paths.
  excel_path <- path
  if (!identical(tolower(tools::file_ext(path)), extension)) {
    excel_path <- tempfile("quipu_sheets_", fileext = paste0(".", extension))
    on.exit(unlink(excel_path), add = TRUE)
    if (!isTRUE(file.copy(path, excel_path, overwrite = FALSE))) {
      QuipuDocs::abort_quipu("errors.excel_sheet_structure_failed")
    }
  }
  detected <- tryCatch(list_sheets(excel_path), error = identity)
  if (inherits(detected, "error")) {
    QuipuDocs::abort_quipu("errors.excel_sheet_structure_failed")
  }
  normalize_sheet_names(detected)
}

is_valid_google_sheets_url <- function(url) {
  is.character(url) && length(url) == 1L && !is.na(url) &&
    grepl(paste0("^https://docs\\.google\\.com/spreadsheets/d/",
                 "[A-Za-z0-9_-]{10,}(?:[/?#]|$)"),
          trimws(url), perl = TRUE)
}
