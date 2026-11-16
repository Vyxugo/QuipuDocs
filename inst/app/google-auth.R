# Local Google Sheets authorization for the desktop Quipu Shiny app.
# OAuth runs interactively in the RStudio R session (not callr::r_bg).
# First authorization temporarily pauses the Shiny event loop until Google
# redirects back to the local callback. Desktop / single-user only.

ch_google_local_browser <- function(hostname) {
  is.character(hostname) && length(hostname) == 1L &&
    !is.na(hostname) && tolower(hostname) %in%
      c("localhost", "127.0.0.1", "::1", "[::1]")
}

ch_google_auth_dir <- function() {
  path <- tools::R_user_dir("chasqui", which = "data")
  path <- file.path(path, "google-sheets")
  if (!dir.exists(path) && !dir.create(path, recursive = TRUE,
                                      showWarnings = FALSE, mode = "0700")) {
    stop("Cannot create the local Quipu credentials directory.", call. = FALSE)
  }
  try(Sys.chmod(path, mode = "0700"), silent = TRUE)
  path
}

ch_google_token_file <- function() file.path(ch_google_auth_dir(), "token.rds")

ch_google_read_token <- function() {
  path <- ch_google_token_file()
  if (!file.exists(path)) return(NULL)
  token <- tryCatch(readRDS(path), error = function(e) NULL)
  if (!inherits(token, "Token2.0")) return(NULL)
  token
}

ch_google_store_token <- function(source) {
  token <- if (inherits(source, "Token2.0")) source else
    tryCatch(readRDS(source), error = function(e) NULL)
  if (!inherits(token, "Token2.0"))
    stop("Google did not return a usable authorization token.", call. = FALSE)
  target <- ch_google_token_file()
  temporary <- tempfile("token-", tmpdir = dirname(target))
  on.exit(unlink(temporary), add = TRUE)
  saveRDS(token, temporary)
  try(Sys.chmod(temporary, mode = "0600"), silent = TRUE)
  # Replace safely on Windows: retain the old token until the new token
  # has actually reached its destination, so a failed rename cannot sign
  # the user out. No credentials are stored in the project directory.
  backup <- tempfile("previous-token-", tmpdir = dirname(target))
  had_old <- file.exists(target)
  if (had_old && !file.rename(target, backup)) {
    stop("Cannot replace the existing Google authorization file.", call. = FALSE)
  }
  if (!file.rename(temporary, target)) {
    if (had_old) file.rename(backup, target)
    stop("Cannot save your Google authorization on this computer.", call. = FALSE)
  }
  if (had_old) unlink(backup)
  invisible(token)
}

ch_google_forget_token <- function() {
  path <- ch_google_token_file()
  if (file.exists(path)) {
    unlink(path)
    if (file.exists(path)) {
      stop("Could not disconnect Google: the saved authorization could not be removed.",
           call. = FALSE)
    }
  }
  invisible(TRUE)
}

# These states distinguish a saved (but not yet verified) authorization from
# a confirmed connection. A saved file alone does not prove Google will grant
# access to a specific sheet or that the refresh token is still valid.
ch_google_auth_status <- function(token, verified = FALSE, required = FALSE) {
  if (is.null(token)) return(if (isTRUE(required)) "required" else "disconnected")
  if (isTRUE(required)) return("access_problem")
  if (isTRUE(verified)) "connected" else "saved"
}

# Google/cli errors may contain terminal ANSI codes. Do not expose the raw
# response in the Shiny interface (long, noisy and sometimes misleading).
ch_google_clean_error <- function(error) {
  msg <- if (inherits(error, "condition")) conditionMessage(error) else
    paste(as.character(error), collapse = " ")
  msg <- gsub("\033\\[[0-9;]*[[:alpha:]]", "", msg, perl = TRUE)
  trimws(msg)
}

ch_google_error_message <- function(error) {
  # The server displays this short English text, never the raw Google/cli
  # response (which can contain terminal colors and misleading details).
  if (inherits(error, c("ch_google_signin_required", "ch_google_access_denied"))) {
    return(ch_google_clean_error(error))
  }
  msg <- ch_google_clean_error(error)
  if (grepl("api.*not.*enabled|api.*disabled|access.not.configured",
            msg, ignore.case = TRUE)) {
    return(paste0("Can't access Google Sheets. ",
                  "Try another Google account."))
  }
  if (grepl("quota|rate.limit|resource.exhausted|\\b429\\b", msg,
            ignore.case = TRUE, perl = TRUE)) {
    return("Google Sheets request limit reached. Try again later.")
  }
  if (grepl("sheet.*not found|worksheet.*not found|no.*sheet.*named|out.of.bounds",
            msg, ignore.case = TRUE)) {
    return("The selected sheet tab was not found. Check the sheet name or number.")
  }
  if (grepl("timeout|timed.out|could.not.resolve|could.not.connect|network|SSL|certificate",
            msg, ignore.case = TRUE)) {
    return("Could not reach Google Sheets. Check your internet connection and try again.")
  }
  if (ch_google_token_error(error) ||
      grepl("\\b401\\b|UNAUTHENTICATED", msg, ignore.case = TRUE, perl = TRUE)) {
    return("Your Google authorization has expired or is invalid. Select Change account to reconnect.")
  }
  # A 404 can mean either an incorrect spreadsheet ID or a restricted file:
  # Google deliberately does not always reveal which one is responsible.
  if (grepl("\\b404\\b|NOT_FOUND|requested.entity.was.not.found",
            msg, ignore.case = TRUE, perl = TRUE)) {
    return("Spreadsheet not found or not accessible. Check the URL and make sure your Google account has Viewer access.")
  }
  if (ch_google_access_error(error)) {
    return("Google Sheets access denied. Check the sharing permissions for the connected account (Viewer access is enough).")
  }
  "Could not load this Google Sheet. Check the URL, selected tab, and account permissions."
}

# The first OAuth handshake must be started from an interactive RStudio R
# session. gargle refuses to obtain a new user token in background sessions,
# which is non-interactive, even if it can later reuse an existing token.
# Injectable dependencies make the procedure testable without network access.
ch_google_authorize_interactive <- function(
    auth_fn = googlesheets4::gs4_auth,
    token_fn = googlesheets4::gs4_token,
    store_fn = ch_google_store_token,
    interactive_fn = interactive) {
  if (!isTRUE(interactive_fn())) {
    stop("Google sign-in needs an interactive local RStudio session. Open Quipu from RStudio.",
         call. = FALSE)
  }
  if (!requireNamespace("gargle", quietly = TRUE) ||
      utils::packageVersion("gargle") < "1.7.0") {
    stop("Update gargle to version 1.7.0 or newer to connect Google Sheets.",
         call. = FALSE)
  }
  client_json <- Sys.getenv("CHASQUI_GOOGLE_OAUTH_CLIENT_JSON", unset = "")
  if (nzchar(client_json) && !file.exists(client_json)) {
    stop("Configured Google OAuth client JSON file was not found.", call. = FALSE)
  }

  # Installed-app + loopback callback is appropriate for local RStudio.
  # Restore the user's global options after authorization.
  previous <- options(gargle_oauth_client_type = "installed",
                      gargle_oob_default = FALSE)
  on.exit(options(previous), add = TRUE)
  if (nzchar(client_json)) {
    googlesheets4::gs4_auth_configure(path = client_json)
  }
  auth_fn(email = NA, scopes = "spreadsheets.readonly",
          cache = FALSE, use_oob = FALSE)
  # gs4_token() returns an httr request; the actual Token2.0 lives in
  # its auth_token member. Also accept a bare token for test injection.
  token_result <- token_fn()
  token <- if (inherits(token_result, "Token2.0")) {
    token_result
  } else if (is.list(token_result)) {
    token_result[["auth_token"]]
  } else {
    NULL
  }
  if (!inherits(token, "Token2.0")) {
    stop("Google did not return a usable authorization token.", call. = FALSE)
  }
  # Persist only in the local OS user directory; never in the project.
  store_fn(token)
  token
}

# Explicitly reuse the already authorized googlesheets4 account from RStudio.
# This path is opt-in: Quipu never adopts a process-level identity silently.
# Existing RStudio credentials may have the standard Sheets scope (which can
# include write access); Quipu itself only reads from the spreadsheet.
ch_google_authorize_cached <- function(
    auth_fn = googlesheets4::gs4_auth,
    token_fn = googlesheets4::gs4_token,
    store_fn = ch_google_store_token,
    interactive_fn = interactive) {
  if (!isTRUE(interactive_fn())) {
    stop("Using the RStudio account requires an interactive local RStudio session.",
         call. = FALSE)
  }
  # This matches the default scope used by a successful gs4_auth() call in
  # RStudio. With a compatible cached credential no new browser login is needed.
  auth_fn(email = TRUE, scopes = "spreadsheets",
          cache = gargle::gargle_oauth_cache(), use_oob = FALSE)
  token_result <- token_fn()
  token <- if (inherits(token_result, "Token2.0")) {
    token_result
  } else if (is.list(token_result)) {
    token_result[["auth_token"]]
  } else {
    NULL
  }
  if (!inherits(token, "Token2.0")) {
    stop("RStudio did not return a usable Google authorization token.",
         call. = FALSE)
  }
  store_fn(token)
  token
}

# With a saved Google account, read with that account first. The anonymous
# request may be rejected by Google's public API client even when the signed-in
# account can read this sheet. Reading anonymously first made that unrelated
# failure appear as a misleading "OAuth client" configuration error.
#
# Without a saved token, public sheets are still read without signing in.
# An authenticated read that fails due to permissions/expired credentials may
# fall back to public access; if both attempts fail, report the *authenticated*
# failure so an anonymous API restriction does not mask the real reason.
ch_google_public_api_error <- function(error) {
  message <- if (inherits(error, "condition")) conditionMessage(error) else
    paste(as.character(error), collapse = " ")
  grepl(paste0("api.*not.*enabled|api.*disabled|access.not.configured|",
               "client.*does not have (sufficient )?permission"),
        message, ignore.case = TRUE, perl = TRUE)
}

ch_google_access_error <- function(error) {
  message <- if (inherits(error, "condition")) conditionMessage(error) else
    paste(as.character(error), collapse = " ")
  if (grepl("quota|rate.limit|resource.exhausted|api.*not.*enabled|api.*disabled",
            message, ignore.case = TRUE)) return(FALSE)
  grepl(paste0("\\b(401|403|404)\\b|PERMISSION_DENIED|UNAUTHENTICATED|",
               "insufficient.permission|access.denied|not.found|forbidden|",
               "unauthorized"), message, ignore.case = TRUE, perl = TRUE)
}

ch_google_token_error <- function(error) {
  message <- if (inherits(error, "condition")) conditionMessage(error) else
    paste(as.character(error), collapse = " ")
  grepl(paste0("invalid.grant|invalid.token|invalid.credentials|refresh.token|",
               "token.*expired|token.*revoked|failed.*refresh"),
        message, ignore.case = TRUE)
}

ch_google_access_condition <- function(message, kind) {
  error <- simpleError(message)
  class(error) <- c(kind, class(error))
  error
}

# read_fn is injectable for offline tests. Never open the Google sign-in
# browser from this reader; all account changes remain explicit UI actions.
ch_google_read_auto <- function(url, hoja, token = NULL,
                                read_fn = quipu::leer_datos) {
  if (!is.null(token)) {
    private <- tryCatch(read_fn(url, hoja = hoja, privada = TRUE,
                                sheets_token = token), error = identity)
    if (!inherits(private, "error")) {
      return(list(data = private, authenticated = TRUE))
    }

    # An authenticated account might be unable to read a sheet that is public,
    # e.g. after credentials expire. Attempt anonymous access only for access
    # failures, never for unrelated network, quota or invalid-tab errors.
    if (!ch_google_access_error(private) &&
        !ch_google_token_error(private) &&
        !ch_google_public_api_error(private)) stop(private)
    public <- tryCatch(read_fn(url, hoja = hoja, privada = FALSE),
                       error = identity)
    if (!inherits(public, "error")) {
      return(list(data = public, authenticated = FALSE))
    }

    # Keep the error from the signed-in request: the anonymous request may
    # fail independently because its API key is disabled or restricted.
    if (ch_google_token_error(private)) {
      stop(ch_google_access_condition(
        "Your Google authorization has expired. Select Change account to reconnect.",
        "ch_google_access_denied"))
    }
    if (ch_google_access_error(private)) {
      stop(ch_google_access_condition(
        paste0("Access denied. Make sure the connected Google account has ",
               "Viewer access to this spreadsheet. Check its sharing permissions ",
               "and URL."),
        "ch_google_access_denied"))
    }
    stop(private)
  }

  public <- tryCatch(read_fn(url, hoja = hoja, privada = FALSE),
                     error = identity)
  if (!inherits(public, "error")) {
    return(list(data = public, authenticated = FALSE))
  }
  if (ch_google_access_error(public) || ch_google_public_api_error(public)) {
    stop(ch_google_access_condition(
      paste0("This sheet could not be read without sign-in. Connect with Google ",
             "to check your access, or verify its public sharing settings."),
      "ch_google_signin_required"))
  }
  stop(public)
}

# Enumerar pestañas sin leer filas; conserva la política de autenticación de lectura.
# `list_fn` permite pruebas sin conexión ni credenciales reales.
ch_google_list_sheets_auto <- function(url, token = NULL,
    list_fn = function(url, privada, token = NULL) {
      if (isTRUE(privada)) {
        googlesheets4::gs4_auth(token = token, scopes = "spreadsheets.readonly")
      } else {
        googlesheets4::gs4_deauth()
      }
      googlesheets4::sheet_names(url)
    }) {
  intentar <- function(privada) {
    tryCatch(qp_nombres_hojas(list_fn(url, privada = privada,
                                      token = if (privada) token else NULL)),
             error = identity)
  }
  if (!is.null(token)) {
    privado <- intentar(TRUE)
    if (!inherits(privado, "error")) {
      return(list(nombres = privado, authenticated = TRUE))
    }
    # No enmascarar errores de red, formato o cuota con un intento anónimo.
    if (!ch_google_access_error(privado) &&
        !ch_google_token_error(privado) &&
        !ch_google_public_api_error(privado)) stop(privado)
    publico <- intentar(FALSE)
    if (!inherits(publico, "error")) {
      return(list(nombres = publico, authenticated = FALSE))
    }
    stop(privado)
  }
  publico <- intentar(FALSE)
  if (!inherits(publico, "error")) {
    return(list(nombres = publico, authenticated = FALSE))
  }
  if (ch_google_access_error(publico) || ch_google_public_api_error(publico)) {
    stop(ch_google_access_condition(
      "No es posible consultar las hojas sin iniciar sesión en Google.",
      "ch_google_signin_required"))
  }
  stop(publico)
}
