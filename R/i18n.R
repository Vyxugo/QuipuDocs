# Translate Quipu messages using the bundled en/es catalogues.

.quipu_i18n_cache <- new.env(parent = emptyenv())

.validate_quipu_language <- function(language) {
  if (!is.character(language) || length(language) != 1L ||
      is.na(language) || !(language %in% c("en", "es"))) {
    stop("Quipu language must be 'en' or 'es'.", call. = FALSE)
  }
  language
}

.load_quipu_catalog <- function(language) {
  language <- .validate_quipu_language(language)
  if (exists(language, envir = .quipu_i18n_cache, inherits = FALSE)) {
    return(get(language, envir = .quipu_i18n_cache, inherits = FALSE))
  }

  filename <- paste0(language, ".json")
  path <- system.file("app", "i18n", filename, package = "QuipuDocs")

  # Fallback for sourcing files directly from the project root in development.
  if (!nzchar(path)) {
    candidate <- file.path("inst", "app", "i18n", filename)
    if (file.exists(candidate)) {
      path <- candidate
    }
  }

  if (!nzchar(path) || !file.exists(path)) {
    stop(sprintf("Quipu translation catalogue not found: %s", filename),
         call. = FALSE)
  }

  catalog <- jsonlite::fromJSON(path, simplifyVector = TRUE)
  if (!is.list(catalog) || is.null(names(catalog)) ||
      anyNA(names(catalog)) || anyDuplicated(names(catalog)) ||
      any(!vapply(catalog, function(value) {
        is.character(value) && length(value) == 1L &&
          !is.na(value) && nzchar(value)
      }, logical(1)))) {
    stop(sprintf("Invalid Quipu translation catalogue: %s", filename),
         call. = FALSE)
  }

  assign(language, catalog, envir = .quipu_i18n_cache)
  catalog
}

#' Translate a Quipu message
#'
#' Keys are language-independent and defined in the bundled JSON catalogues.
#' Pass the session language explicitly when translating user-facing text in
#' Shiny. Do not store a per-user language in global R options.
#'
#' @param key A message key, such as `"errors.empty_template_fields"`.
#' @param language Either `"en"` (default) or `"es"`.
#' @param ... Values for positional `sprintf()` placeholders.
#' @return A translated character string.
#' @export
translate_quipu <- function(key, language = "en", ...) {
  language <- .validate_quipu_language(language)
  if (!is.character(key) || length(key) != 1L || is.na(key) ||
      !nzchar(key)) {
    stop("Quipu message key must be a non-empty string.", call. = FALSE)
  }

  catalog <- .load_quipu_catalog(language)
  template <- catalog[[key]]
  if (is.null(template)) {
    stop(sprintf("Unknown Quipu message key: %s", key), call. = FALSE)
  }

  arguments <- list(...)
  if (length(arguments) == 0L) {
    return(template)
  }
  tryCatch(
    do.call(sprintf, c(list(fmt = template), arguments)),
    error = function(error) {
      stop(sprintf("Invalid parameters for Quipu message: %s", key),
           call. = FALSE)
    }
  )
}

.new_quipu_condition <- function(key, category, parameters) {
  message <- do.call(
    translate_quipu,
    c(list(key = key, language = "en"), parameters)
  )
  structure(
    list(message = message, call = NULL, key = key,
         parameters = parameters),
    class = c(paste0("quipu_", category), "quipu_condition",
              category, "condition")
  )
}

#' Raise a localizable Quipu error
#'
#' The condition stores a language-neutral message key and its parameters.
#' Translate it in the Shiny session with `format_quipu_condition()`.
#'
#' @param key A message key in the `errors.*` namespace.
#' @param ... Values for placeholders in the translated message.
#' @return Never returns; raises a `quipu_error` condition.
#' @export
abort_quipu <- function(key, ...) {
  stop(.new_quipu_condition(key, "error", list(...)))
}

#' Raise a localizable Quipu warning
#'
#' @inheritParams abort_quipu
#' @return Invisibly returns `NULL` after signaling a warning.
#' @export
warn_quipu <- function(key, ...) {
  warning(.new_quipu_condition(key, "warning", list(...)))
  invisible(NULL)
}

#' Signal a localizable Quipu message
#'
#' @inheritParams abort_quipu
#' @return Invisibly returns `NULL` after signaling a message.
#' @export
inform_quipu <- function(key, ...) {
  message(.new_quipu_condition(key, "message", list(...)))
  invisible(NULL)
}

#' Format a Quipu condition for the user's selected language
#'
#' External errors are deliberately not shown verbatim to users: they are
#' represented by a generic localized message. Log their technical details
#' separately when diagnosing failures.
#'
#' @param condition A condition object returned by `tryCatch()` or a handler.
#' @param language The current session language, `"en"` or `"es"`.
#' @return A translated, user-facing character string.
#' @export
format_quipu_condition <- function(condition, language = "en") {
  language <- .validate_quipu_language(language)
  if (!inherits(condition, "quipu_condition")) {
    return(translate_quipu("errors.unexpected", language = language))
  }
  do.call(
    translate_quipu,
    c(list(key = condition$key, language = language),
      condition$parameters)
  )
}
