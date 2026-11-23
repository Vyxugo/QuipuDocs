# Shared text markers and individual media sources.

.studio_suggest_sources <- function(fields, columns = character()) {
  # Without loaded data, names(rv$datos) is NULL. Certificate fields must
  # remain editable as manual sources until a data table is available.
  if (is.null(fields)) fields <- character()
  if (is.null(columns)) columns <- character()
  if (!is.character(fields) || anyNA(fields) ||
      !is.character(columns) || anyNA(columns)) {
    abort_quipu("errors.studio_invalid_source")
  }
  fields <- unique(fields[nzchar(fields)])
  if (!length(fields)) return(stats::setNames(character(), character()))
  # auto_map_fields() normalizes keys; preserve the actual template field
  # labels in the returned mapping for callers that index by original key.
  suggestions <- auto_map_fields(normalize_field_name(fields), columns)
  names(suggestions) <- fields
  # A certificate participant field may be supplied by a single name column.
  for (field in fields) {
    suggested <- suggestions[field]
    if (length(suggested) != 1L || is.na(suggested) ||
        !identical(unname(suggested), .MANUAL_SOURCE) ||
        !identical(normalize_field_name(field), "participante")) next
    candidates <- columns[normalize_field_name(columns) == "nombre"]
    if (length(candidates) == 1L) suggestions[[field]] <- candidates[[1L]]
  }
  suggestions
}

.studio_initial_sources <- function(fields, columns = character(),
                                    current = list(), explicit = character()) {
  if (is.null(fields)) fields <- character()
  if (is.null(columns)) columns <- character()
  fields <- unique(fields)
  suggested <- .studio_suggest_sources(fields, columns)
  allowed <- c(.MANUAL_SOURCE, "__today__", "__date__", columns)
  result <- stats::setNames(vector("list", length(fields)), fields)
  for (field in fields) {
    previous <- current[[field]]
    if (field %in% explicit && is.character(previous) &&
        length(previous) == 1L && !is.na(previous) && previous %in% allowed) {
      result[[field]] <- previous
    } else {
      result[[field]] <- suggested[[field]] %||% .MANUAL_SOURCE
    }
  }
  result
}

.studio_valid_source <- function(field, source, fields, columns) {
  is.character(field) && length(field) == 1L && !is.na(field) &&
    field %in% fields && is.character(source) && length(source) == 1L &&
    !is.na(source) && source %in% c(.MANUAL_SOURCE, "__today__", "__date__", columns)
}

.studio_element_fields <- function(element) {
  if (!is.list(element) || !is.character(element$text) ||
      length(element$text) != 1L) return(character())
  extract_text_fields(element$text)
}

.studio_effective_source <- function(field, sources = list(),
                                     columns = character()) {
  allowed <- c(.MANUAL_SOURCE, "__today__", "__date__", columns)
  assigned <- sources[[field]]
  if (is.character(assigned) && length(assigned) == 1L &&
      !is.na(assigned) && assigned %in% allowed) return(assigned)
  suggested <- unname(.studio_suggest_sources(field, columns)[field])
  if (is.character(suggested) && length(suggested) == 1L &&
      !is.na(suggested) && suggested %in% allowed) suggested else .MANUAL_SOURCE
}

# Stable source keys for independent image and QR objects.
.studio_media_field_name <- function(id) {
  paste0("qp_studio_", paste(sprintf("%02x", as.integer(charToRaw(id))),
                             collapse = ""))
}

.studio_media_render_element <- function(element, values = NULL) {
  if (element$type %in% c("image", "qr") &&
      is.character(element$source_column) &&
      length(element$source_column) == 1L &&
      !is.na(element$source_column) && nzchar(element$source_column)) {
    field <- .studio_media_field_name(element$id)
    direct <- normalize_field_name(element$source_column)
    if (!is.null(values) && !field %in% names(values) &&
        direct %in% names(values)) field <- direct
    element$text <- paste0("{{", field, "}}")
  }
  element
}
