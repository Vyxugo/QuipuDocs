# Import data and handle source errors

load_data <- function() {
  google_loaded_private(FALSE)
  d <- switch(input$origen,
    archivo = { S(input$archivo); read_data(input$archivo$datapath, sheet = selected_sheet(),
                                             original_filename = input$archivo$name,
                                             language = current_language()) },
    google = {
      # Prefer an explicitly saved account. Public sheets remain readable
      # without a token, and an access failure may fall back to anonymous.
      token <- if (google_is_local_session()) google_token() else NULL
      result <- google_read_auto(input$url, sheet = selected_sheet(), token = token)
      if (isTRUE(result$authenticated)) {
        google_verified(TRUE)
        google_loaded_private(TRUE)
        # The Token2.0 object may have refreshed itself during the request.
        # Persist it so reopening RStudio can reuse the refreshed token.
        saved <- tryCatch(google_store_token(token), error = identity)
        if (inherits(saved, "error")) {
          google_error(t("ui.google.token_not_saved"))
        }
      }
      result$data
    },
    pegar = parse_table_text(input$pegado),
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
    withProgress(message = t("ui.data.reading"), load_data())
    NULL
  }, error = identity)
  if (inherits(r, "error")) {
    if (identical(input$origen, "google")) google_verified(FALSE)
    if (inherits(r, c("quipu_google_signin_required", "quipu_google_access_denied"))) {
      google_auth_required(TRUE)
      google_verified(FALSE)
      google_error(r)
    } else if (identical(input$origen, "google")) {
      # One concise inline error, not a second red toast with raw ANSI codes.
      data_error(r)
    } else {
      data_error(r)
      notify_user(r)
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
