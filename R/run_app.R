#' Launch the Quipu application
#'
#' Starts the Shiny application bundled in the Quipu package or returns its
#' application object without running a server.
#'
#' @param run Whether to start the application (default `TRUE`). Set to
#'   `FALSE` to obtain a `shiny.appobj` for inspection or testing.
#' @param launch.browser Whether to open the system browser when running.
#' @param ... Additional arguments passed to [shiny::runApp()], such as `port`.
#' @return The return value of [shiny::runApp()], or a `shiny.appobj` when
#'   `run = FALSE`.
#' @importFrom DT DTOutput datatable
#' @importFrom bslib bs_theme page_navbar
#' @export
#' @examples
#' if (interactive()) quipu()
quipu <- function(run = TRUE, launch.browser = TRUE, ...) {
  if (!is.logical(run) || length(run) != 1L || is.na(run)) {
    abort_quipu("errors.app_run_invalid")
  }
  if (!is.logical(launch.browser) || length(launch.browser) != 1L ||
      is.na(launch.browser)) {
    abort_quipu("errors.app_browser_invalid")
  }

  app_dir <- system.file("app", package = "QuipuDocs")
  if (!nzchar(app_dir) ||
      !file.exists(file.path(app_dir, "global.R")) ||
      !file.exists(file.path(app_dir, "ui.R")) ||
      !file.exists(file.path(app_dir, "server.R"))) {
    abort_quipu("errors.app_directory_missing")
  }
  app <- shiny::shinyAppDir(app_dir)
  if (!run) return(app)

  previous_limit <- getOption("shiny.maxRequestSize")
  on.exit(options(shiny.maxRequestSize = previous_limit), add = TRUE)
  options(shiny.maxRequestSize = 50 * 1024^2)
  shiny::runApp(app, launch.browser = launch.browser, ...)
}
