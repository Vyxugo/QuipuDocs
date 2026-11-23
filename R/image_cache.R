.quipu_image_cache_marker <- ".quipu_cache"
.quipu_image_cache_signature <- "quipu_image_cache_v1"

#' Create a private image cache
#'
#' Creates a temporary directory for image resources belonging to one Shiny
#' session or document generation job. Image downloads remain explicit and are
#' not performed when a cache is created.
#'
#' The caller is responsible for removing the directory with
#' [clear_image_cache()] when the session or job finishes.
#'
#' @return The path to a new private temporary directory.
#' @export
create_image_cache <- function() {
  cache_dir <- tempfile(pattern = "quipu_image_cache_", tmpdir = tempdir())

  created <- dir.create(
    cache_dir,
    mode = "0700",
    recursive = FALSE,
    showWarnings = FALSE
  )
  if (!isTRUE(created)) {
    abort_quipu("errors.image_cache_creation_failed")
  }

  marker_path <- file.path(cache_dir, .quipu_image_cache_marker)
  initialized <- tryCatch(
    {
      writeLines(.quipu_image_cache_signature, marker_path, useBytes = TRUE)
      .validate_image_cache(cache_dir)
      TRUE
    },
    error = function(error) FALSE,
    warning = function(warning) FALSE
  )
  if (!initialized) {
    suppressWarnings(unlink(cache_dir, recursive = TRUE, force = TRUE))
    abort_quipu("errors.image_cache_creation_failed")
  }

  cache_dir
}

#' Remove a private image cache
#'
#' Deletes a cache directory previously created by [create_image_cache()].
#' Directories outside the current R session's temporary directory are never
#' removed, even if they contain a matching cache marker.
#'
#' @param cache_dir A directory returned by [create_image_cache()].
#' @return Invisibly returns `TRUE` when the cache has been removed.
#' @export
clear_image_cache <- function(cache_dir) {
  .validate_image_cache(cache_dir)

  status <- tryCatch(
    unlink(cache_dir, recursive = TRUE, force = TRUE),
    error = function(error) 1L,
    warning = function(warning) 1L
  )
  if (!identical(status, 0L) || dir.exists(cache_dir)) {
    abort_quipu("errors.image_cache_cleanup_failed")
  }

  invisible(TRUE)
}

# Validate the marker and the directory boundary before writing or deleting.
.validate_image_cache <- function(cache_dir) {
  if (!is.character(cache_dir) || length(cache_dir) != 1L ||
      is.na(cache_dir) || !nzchar(cache_dir) || !dir.exists(cache_dir)) {
    abort_quipu("errors.invalid_image_cache")
  }

  cache_path <- tryCatch(
    normalizePath(cache_dir, winslash = "/", mustWork = TRUE),
    error = function(error) NA_character_,
    warning = function(warning) NA_character_
  )
  temp_path <- tryCatch(
    normalizePath(tempdir(), winslash = "/", mustWork = TRUE),
    error = function(error) NA_character_,
    warning = function(warning) NA_character_
  )
  if (is.na(cache_path) || is.na(temp_path)) {
    abort_quipu("errors.invalid_image_cache")
  }

  # Cache directories must be direct children of this R process's tempdir().
  actual_parent <- dirname(cache_path)
  if (.Platform$file.sep == "\\") {
    actual_parent <- tolower(actual_parent)
    temp_path <- tolower(temp_path)
  }
  if (!identical(actual_parent, temp_path) ||
      !startsWith(basename(cache_path), "quipu_image_cache_")) {
    abort_quipu("errors.invalid_image_cache")
  }

  cache_link <- tryCatch(Sys.readlink(cache_dir),
                         error = function(error) NA_character_)
  if (length(cache_link) == 1L && !is.na(cache_link) && nzchar(cache_link)) {
    abort_quipu("errors.invalid_image_cache")
  }

  marker_path <- file.path(cache_path, .quipu_image_cache_marker)
  marker_link <- tryCatch(Sys.readlink(marker_path),
                          error = function(error) NA_character_)
  marker_info <- file.info(marker_path)
  if (!file.exists(marker_path) ||
      (length(marker_link) == 1L && !is.na(marker_link) &&
       nzchar(marker_link)) ||
      nrow(marker_info) != 1L || is.na(marker_info$size) ||
      is.na(marker_info$isdir) || marker_info$isdir ||
      marker_info$size > 128L) {
    abort_quipu("errors.invalid_image_cache")
  }

  valid_marker <- tryCatch(
    identical(
      readLines(marker_path, n = 1L, warn = FALSE),
      .quipu_image_cache_signature
    ),
    error = function(error) FALSE,
    warning = function(warning) FALSE
  )
  if (!valid_marker) {
    abort_quipu("errors.invalid_image_cache")
  }

  invisible(TRUE)
}
