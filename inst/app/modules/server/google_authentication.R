# Google authentication and connection state

google_token <- reactiveVal(NULL)
google_busy <- reactiveVal(FALSE)
google_error <- reactiveVal(NULL)
google_auth_required <- reactiveVal(FALSE)
google_loaded_private <- reactiveVal(FALSE)
google_verified <- reactiveVal(FALSE)

google_is_local_session <- function() {
  google_is_local_browser(session$clientData$url_hostname)
}
observeEvent(session$clientData$url_hostname, {
  if (google_is_local_session()) {
    google_token(google_read_token())
    # An RDS token on disk is not proof of an active Google connection.
    google_verified(FALSE)
  }
}, once = TRUE)

output$google_login_ui <- renderUI({
  token <- google_token()
  needed <- google_auth_required()
  error <- google_error()
  verified <- google_verified()
  if (!google_is_local_session()) {
    return(div(class = "qp-google-auth-info", role = "status",
      t("ui.google.local_only")))
  }
  if (isTRUE(google_busy())) {
    return(div(class = "qp-google-auth-info", role = "status",
      icon("spinner"), t("ui.google.open_browser")))
  }
  state <- google_auth_status(token, verified = verified, required = needed)
  div(class = "qp-google-auth-info", role = "status",
    div(class = "qp-google-auth-line",
      switch(state,
        disconnected = tagList(icon("circle-user"), t("ui.google.disconnected")),
        required = tagList(icon("lock"), t("ui.google.required")),
        saved = tagList(icon("circle-user"), t("ui.google.saved")),
        access_problem = tagList(icon("triangle-exclamation"), t("ui.google.unverified")),
        connected = tagList(span(class = "qp-google-connected",
          icon("circle-check"), t("ui.google.connected")))),
      div(class = "qp-google-auth-actions",
        # Never hide this button when disconnected. Public sheets still load
        # without authentication, and private ones may request it on demand.
        actionButton("google_connect",
          if (is.null(token)) t("ui.google.connect") else
            if (isTRUE(needed)) t("ui.google.reconnect") else t("ui.google.change_account"),
          class = if (is.null(token)) "btn btn-primary btn-sm" else "btn btn-outline-primary btn-sm"),
        actionButton("google_rstudio", t("ui.google.rstudio"),
          class = "btn btn-outline-secondary btn-sm",
          title = t("ui.google.rstudio_help")),
        if (!is.null(token)) actionButton("google_disconnect", t("ui.google.disconnect"),
          class = "btn btn-outline-secondary btn-sm"))),
    if (is.null(token)) tags$small(class = "qp-google-public-hint",
      t("ui.google.public")),
    if (!is.null(error)) div(class = "qp-google-auth-error",
      if (inherits(error, "condition")) localize_error(error) else error))
})

observeEvent(input$google_connect, {
  if (!google_is_local_session()) return(notify_user(t("ui.google.local_required")))
  if (isTRUE(google_busy())) return()
  google_error(NULL)
  google_busy(TRUE)
  # Paint the status before the local OAuth browser handshake. onFlushed()
  # is *outside* a reactive consumer: all reactive reads there need isolate().
  session$onFlushed(function() {
    on.exit(google_busy(FALSE), add = TRUE)
    if (session$isClosed()) return(invisible(NULL))
    result <- tryCatch(google_authorize_interactive(),
                       error = identity, interrupt = identity)
    if (inherits(result, "interrupt")) {
      google_error(t("ui.google.interrupted"))
      return(invisible(NULL))
    }
    if (inherits(result, "error")) {
      google_error(result)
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
# the account previously selected in Quipu. No automatic cache adoption.
observeEvent(input$google_rstudio, {
  if (!google_is_local_session()) return(notify_user(t("ui.google.rstudio_local")))
  if (isTRUE(google_busy())) return()
  google_error(NULL)
  google_busy(TRUE)
  session$onFlushed(function() {
    on.exit(google_busy(FALSE), add = TRUE)
    if (session$isClosed()) return(invisible(NULL))
    result <- tryCatch(google_authorize_cached(),
                       error = identity, interrupt = identity)
    if (inherits(result, "interrupt")) {
      google_error(t("ui.google.rstudio_interrupted"))
      return(invisible(NULL))
    }
    if (inherits(result, "error")) {
      google_error(result)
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
  result <- tryCatch(google_forget_token(), error = identity)
  if (inherits(result, "error")) {
    google_error(result)
    return(invisible(NULL))
  }
  # Clear the process-level googlesheets4 authorization as well as the file.
  # Even if the library-level reset fails, clear Quipu's own credentials.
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
