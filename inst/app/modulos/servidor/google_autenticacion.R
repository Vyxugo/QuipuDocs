# Autenticación y estado de Google Sheets

# Conexión y lectura de datos
# Local desktop Google account. Saved accounts are used first; without one,
# public Sheets can be read anonymously.
# Restore this OS user's saved credential on each fresh local Shiny session;
# never read a machine-local token in a hosted/multi-user Shiny session.
google_token <- reactiveVal(NULL)
google_busy <- reactiveVal(FALSE)
google_error <- reactiveVal(NULL)
google_auth_required <- reactiveVal(FALSE)
google_loaded_private <- reactiveVal(FALSE)
google_verified <- reactiveVal(FALSE)

google_is_local <- function() {
  ch_google_local_browser(session$clientData$url_hostname)
}
observeEvent(session$clientData$url_hostname, {
  if (google_is_local()) {
    google_token(ch_google_read_token())
    # An RDS token on disk is not proof of an active Google connection.
    google_verified(FALSE)
  }
}, once = TRUE)

output$google_login_ui <- renderUI({
  token <- google_token()
  needed <- google_auth_required()
  error <- google_error()
  verified <- google_verified()
  if (!google_is_local()) {
    return(div(class = "ch-google-auth-info", role = "status",
      "Google sign-in is available in local Quipu only. Public sheets require no sign-in."))
  }
  if (isTRUE(google_busy())) {
    return(div(class = "ch-google-auth-info", role = "status",
      icon("spinner"), " Sign in to Google in your browser."))
  }
  state <- ch_google_auth_status(token, verified = verified, required = needed)
  div(class = "ch-google-auth-info", role = "status",
    div(class = "ch-google-auth-line",
      switch(state,
        disconnected = tagList(icon("circle-user"), " Google not connected"),
        required = tagList(icon("lock"), " Google access needed"),
        saved = tagList(icon("circle-user"), " Google authorization saved"),
        access_problem = tagList(icon("triangle-exclamation"), " Google access not confirmed"),
        connected = tagList(span(class = "ch-google-connected",
          icon("circle-check"), " Google connected"))),
      div(class = "ch-google-auth-actions",
        # Never hide this button when disconnected. Public sheets still load
        # without authentication, and private ones may request it on demand.
        actionButton("google_connect",
          if (is.null(token)) "Connect with Google" else
            if (isTRUE(needed)) "Reconnect / change" else "Change account",
          class = if (is.null(token)) "btn btn-primary btn-sm" else "btn btn-outline-primary btn-sm"),
        actionButton("google_rstudio", "Use RStudio account",
          class = "btn btn-outline-secondary btn-sm",
          title = "Reuse a Google Sheets authorization already saved by RStudio"),
        if (!is.null(token)) actionButton("google_disconnect", "Disconnect",
          class = "btn btn-outline-secondary btn-sm"))),
    if (is.null(token)) tags$small(class = "ch-google-public-hint",
      "Public sheets load without sign-in."),
    if (!is.null(error)) div(class = "ch-google-auth-error", error))
})

observeEvent(input$google_connect, {
  if (!google_is_local()) return(aviso("Google sign-in requires local Quipu."))
  if (isTRUE(google_busy())) return()
  google_error(NULL)
  google_busy(TRUE)
  # Paint the status before the local OAuth browser handshake. onFlushed()
  # is *outside* a reactive consumer: all reactive reads there need isolate().
  session$onFlushed(function() {
    on.exit(google_busy(FALSE), add = TRUE)
    if (session$isClosed()) return(invisible(NULL))
    result <- tryCatch(ch_google_authorize_interactive(),
                       error = identity, interrupt = identity)
    if (inherits(result, "interrupt")) {
      google_error("Google sign-in was interrupted. Choose Connect to retry.")
      return(invisible(NULL))
    }
    if (inherits(result, "error")) {
      google_error(paste("Google sign-in failed:", ch_google_clean_error(result)))
      return(invisible(NULL))
    }
    # Inspect the previous data source BEFORE changing authorization.
    had_private_data <- shiny::isolate(google_loaded_private())
    google_token(result)
    # OAuth completion confirms authorization, not successful Sheets access.
    google_verified(FALSE)
    google_auth_required(FALSE)
    google_error(NULL)
    # Account may have changed: do not display another account's private data.
    if (isTRUE(had_private_data)) rv$datos <- NULL
    google_loaded_private(FALSE)
    invisible(NULL)
  }, once = TRUE)
})
# This action is explicit, since the cached RStudio account may differ from
# the account previously selected in Chasqui. No automatic cache adoption.
observeEvent(input$google_rstudio, {
  if (!google_is_local()) return(aviso("Use the RStudio account only in local Quipu."))
  if (isTRUE(google_busy())) return()
  google_error(NULL)
  google_busy(TRUE)
  session$onFlushed(function() {
    on.exit(google_busy(FALSE), add = TRUE)
    if (session$isClosed()) return(invisible(NULL))
    result <- tryCatch(ch_google_authorize_cached(),
                       error = identity, interrupt = identity)
    if (inherits(result, "interrupt")) {
      google_error("RStudio account selection was interrupted. Try again.")
      return(invisible(NULL))
    }
    if (inherits(result, "error")) {
      google_error(paste("Could not use the RStudio account:",
                         ch_google_clean_error(result)))
      return(invisible(NULL))
    }
    had_private_data <- shiny::isolate(google_loaded_private())
    google_token(result)
    # OAuth completion confirms authorization, not successful Sheets access.
    google_verified(FALSE)
    google_auth_required(FALSE)
    google_error(NULL)
    if (isTRUE(had_private_data)) rv$datos <- NULL
    google_loaded_private(FALSE)
    invisible(NULL)
  }, once = TRUE)
})

observeEvent(input$google_disconnect, {
  if (isTRUE(google_busy())) return()
  result <- tryCatch(ch_google_forget_token(), error = identity)
  if (inherits(result, "error")) {
    google_error(ch_google_clean_error(result))
    return(invisible(NULL))
  }
  # Clear the process-level googlesheets4 authorization as well as the file.
  # Even if the library-level reset fails, clear Chasqui's own credentials.
  try(googlesheets4::gs4_deauth(), silent = TRUE)
  google_token(NULL)
  google_verified(FALSE)
  google_auth_required(FALSE)
  google_error(NULL)
  # Clear data read with Google credentials; anonymous Sheets and uploaded
  # Excel are unaffected.
  if (isTRUE(google_loaded_private())) rv$datos <- NULL
  google_loaded_private(FALSE)
})
observeEvent(input$url, {
  google_auth_required(FALSE)
  google_error(NULL)
}, ignoreInit = TRUE)
