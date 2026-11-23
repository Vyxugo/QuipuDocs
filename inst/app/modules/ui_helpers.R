# Shared helpers for the local Shiny application.

`%||%` <- function(left, right) {
  if (is.null(left) || length(left) == 0L ||
      (length(left) == 1L && is.na(left))) right else left
}

is_qr_field_name <- function(x) {
  values <- tolower(as.character(x))
  result <- grepl("^qr($|_)", values)
  result[is.na(values)] <- FALSE
  result
}
