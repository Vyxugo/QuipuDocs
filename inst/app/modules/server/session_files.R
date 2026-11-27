# Session-scoped temporary files and uploads

image_cache <- NULL
get_image_cache <- function() {
  if (is.null(image_cache)) {
    image_cache <<- create_image_cache()
    register_temporary_file(image_cache)
  }
  image_cache
}
session_files <- character()
register_temporary_file <- function(rutas) {
  session_files <<- c(session_files, rutas)
  invisible(rutas)
}
session$onSessionEnded(function() {
  unlink(unique(c(session_files, preview_dir)), recursive = TRUE, force = TRUE)
})
save_uploaded_file <- function(subida, admitidas) {
  req(subida)
  if (!is.data.frame(subida) || nrow(subida) != 1L ||
      !all(c("name", "datapath") %in% names(subida)) ||
      !file.exists(subida$datapath[[1L]]))
    QuipuDocs::abort_quipu("errors.shiny_upload_failed")
  ext <- tolower(tools::file_ext(subida$name[[1L]]))
  if (!ext %in% admitidas) {
    QuipuDocs::abort_quipu("errors.shiny_unsupported_upload")
  }
  destino <- tempfile("quipu_plantilla_", fileext = paste0(".", ext))
  if (!isTRUE(file.copy(subida$datapath[[1L]], destino))) {
    QuipuDocs::abort_quipu("errors.shiny_upload_failed")
  }
  register_temporary_file(destino)
  destino
}
