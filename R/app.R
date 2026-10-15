#' Launch the Chasqui web app
#'
#' Opens the Shiny app stored in `inst/app/` (ui.R, server.R and the www folder).
#'
#' @param ejecutar If `TRUE` (default), runs the app in the browser. If `FALSE`,
#'   returns the `shinyApp` object (useful to deploy on a server).
#' @param ... Further arguments passed to `shiny::runApp()`, e.g. `port = 4040`.
#' @return Runs the app, or a `shinyApp` object when `ejecutar = FALSE`.
#'
#' @name chasqui_app
#' @usage chasqui_app(ejecutar = TRUE, ...)
#' @export
#'
#' @examples
#'
#' library(chasqui)
#'
#' if (interactive()) chasqui_app()
NULL

chasqui_app <- function(ejecutar = TRUE, ...) {
  options(shiny.maxRequestSize = 50 * 1024^2)
  dir <- system.file("app", package = "chasqui")
  if (!nzchar(dir)) stop("The app folder was not found inside the package.", call. = FALSE)
  if (isTRUE(ejecutar)) shiny::runApp(dir, launch.browser = TRUE, ...) else shiny::shinyAppDir(dir)
}