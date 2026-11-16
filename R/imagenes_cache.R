# Phase 3: URL image resources. Network access is always explicit/on demand.
# A resource is a reference to a validated temporary file, never a URL token.

#' Create a private temporary cache for image resources
#'
#' The caller should create one cache per Shiny session (or job) and clean it up
#' when that session ends. Neither importing data nor inferring column types
#' downloads images.
#'
#' @return A private temporary directory path.
#' @export
crear_cache_imagenes <- function() {
  ruta <- tempfile("chasqui_image_cache_")
  if (!dir.create(ruta, mode = "0700", recursive = TRUE)) {
    stop("Could not create the image cache.", call. = FALSE)
  }
  writeLines("chasqui_image_cache_v1", file.path(ruta, ".chasqui_cache"))
  ruta
}

#' Remove a private image cache
#'
#' Only directories created with `crear_cache_imagenes()` are accepted.
#'
#' @param cache_dir Directory returned by `crear_cache_imagenes()`.
#' @return Invisibly `TRUE`.
#' @export
limpiar_cache_imagenes <- function(cache_dir) {
  .comprobar_cache_imagenes(cache_dir)
  unlink(cache_dir, recursive = TRUE)
  invisible(TRUE)
}

.comprobar_cache_imagenes <- function(cache_dir) {
  if (!is.character(cache_dir) || length(cache_dir) != 1L ||
      is.na(cache_dir) || !dir.exists(cache_dir) ||
      !file.exists(file.path(cache_dir, ".chasqui_cache")) ||
      !identical(readLines(file.path(cache_dir, ".chasqui_cache"),
                           warn = FALSE, n = 1L), "chasqui_image_cache_v1")) {
    stop("Invalid Chasqui image cache directory.", call. = FALSE)
  }
  invisible(TRUE)
}

