#' Open the local Quipu application
#'
#' Starts the Shiny application distributed inside the installed package.
#' No development directory, setup script, or external web server is required.
#'
#' @param ejecutar If `TRUE`, start the application. If `FALSE`, return the
#'   Shiny application object without starting a server.
#' @param launch.browser If `TRUE`, open the app in the system's default
#'   web browser (Edge, Brave, Chrome, or another configured browser).
#'   Set to `FALSE` to disable automatic opening.
#' @param ... Other arguments passed to [shiny::runApp()], such as `port`.
#' @return The result of `runApp()`, or a `shiny.appobj` when
#'   `ejecutar = FALSE`.
#' @importFrom DT DTOutput datatable
#' @importFrom bslib bs_theme page_navbar
#' @export
#' @examples
#' if (interactive()) quipu()
quipu <- function(ejecutar = TRUE, launch.browser = TRUE, ...) {
  app_dir <- system.file("app", package = "quipu")

  if (!nzchar(app_dir) || !file.exists(file.path(app_dir, "server.R"))) {
    stop(
      "No se encontr\u00f3 la aplicaci\u00f3n Shiny dentro del paquete quipu. ",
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

  # Abrir el navegador predeterminado y permitir su configuracion explicita.
  shiny::runApp(app_dir, launch.browser = launch.browser, ...)
}

#' Open Quipu using the historical Chasqui entry point
#'
#' Kept for scripts that still call `chasqui()`. It delegates to [quipu()]
#' without changing arguments or how the system browser is opened.
#'
#' @inheritParams quipu
#' @seealso [quipu()]
#' @return See [quipu()].
#' @export
chasqui <- function(ejecutar = TRUE, launch.browser = TRUE, ...) {
  quipu(ejecutar = ejecutar, launch.browser = launch.browser, ...)
}
