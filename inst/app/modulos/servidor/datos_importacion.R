# Carga, errores y sincronización de datos

cargar <- function() {
  google_loaded_private(FALSE)
  d <- switch(input$origen,
    archivo = { S(input$archivo); leer_datos(input$archivo$datapath, hoja = hoja_val(),
                                             nombre_archivo = input$archivo$name) },
    google = {
      # Prefer an explicitly saved account. Public sheets remain readable
      # without a token, and an access failure may fall back to anonymous.
      token <- if (google_is_local()) google_token() else NULL
      result <- ch_google_read_auto(input$url, hoja = hoja_val(), token = token)
      if (isTRUE(result$authenticated)) {
        google_verified(TRUE)
        google_loaded_private(TRUE)
        # The Token2.0 object may have refreshed itself during the request.
        # Persist it so reopening RStudio can reuse the refreshed token.
        saved <- tryCatch(ch_google_store_token(token), error = identity)
        if (inherits(saved, "error")) {
          google_error("Google connected, but the session could not be saved for next time.")
        }
      }
      result$data
    },
    pegar = datos_desde_texto(input$pegado),
    manual = { S(rv$manual); rv$manual })
  rv$datos <- d
  google_auth_required(FALSE)
}
# A new spreadsheet defines a new mapping generation. Late responses from
# selectors belonging to the previous table must never change this table.
observeEvent(rv$datos, {
  rv$studio_epoch <- rv$studio_epoch + 1L
  rv$studio_last_seq <- list()
}, ignoreInit = TRUE)
observeEvent(input$cargar, {
  # A failed reload must not silently leave a previous spreadsheet active.
  rv$datos <- NULL
  data_error(NULL)
  google_error(NULL)
  r <- tryCatch({
    withProgress(message = "Reading data...", cargar())
    NULL
  }, error = identity)
  if (inherits(r, "error")) {
    if (identical(input$origen, "google")) google_verified(FALSE)
    if (inherits(r, c("ch_google_signin_required", "ch_google_access_denied"))) {
      google_auth_required(TRUE)
      google_verified(FALSE)
      google_error(ch_google_error_message(r))
    } else if (identical(input$origen, "google")) {
      # One concise inline error, not a second red toast with raw ANSI codes.
      data_error(ch_google_error_message(r))
    } else {
      data_error(conditionMessage(r))
      aviso(conditionMessage(r))
    }
  }
  # Never navigate automatically. The user chooses when to open the editor.
})
# Switching data sources never silently keeps a previously loaded table.
observeEvent(input$origen, {
  rv$datos <- NULL
  data_error(NULL)
  google_error(NULL)
  google_auth_required(FALSE)
  google_loaded_private(FALSE)
}, ignoreInit = TRUE)
observeEvent(input$archivo, {
  rv$datos <- NULL
  data_error(NULL)
}, ignoreInit = TRUE)
