#' Open the local Chasqui application
#'
#' Starts the Shiny application distributed inside the installed package.
#' No development directory, setup script, or external web server is required.
#'
#' @param ejecutar If `TRUE`, start the application. If `FALSE`, return the
#'   Shiny application object without starting a server.
#' @param ... Arguments passed to [shiny::runApp()], such as `port` and
#'   `launch.browser`.
#' @return The result of `runApp()`, or a `shiny.appobj` when
#'   `ejecutar = FALSE`.
#' @importFrom DT DTOutput datatable
#' @importFrom bslib bs_theme page_navbar
#' @export
#' @examples
#' if (interactive()) chasqui()
chasqui <- function(ejecutar = TRUE, ...) {
  app_dir <- system.file("app", package = "chasqui")

  if (!nzchar(app_dir) || !file.exists(file.path(app_dir, "server.R"))) {
    stop(
      "No se encontr\u00f3 la aplicaci\u00f3n Shiny dentro del paquete chasqui. ",
      "Reinstala el paquete desde una distribuci\u00f3n completa.",
      call. = FALSE
    )
  }

  if (!isTRUE(ejecutar)) {
    return(shiny::shinyAppDir(app_dir))
  }

  # The upload size belongs to this invocation, not to the user's R session.
  # Restore the previous setting even when the app is stopped or errors.
  old_limit <- getOption("shiny.maxRequestSize")
  on.exit(options(shiny.maxRequestSize = old_limit), add = TRUE)
  options(shiny.maxRequestSize = 50 * 1024^2)

  # Let runApp() manage the browser, port and life cycle. Forward arguments
  # unchanged so callers can override launch.browser without duplication.
  shiny::runApp(app_dir, ...)
}
