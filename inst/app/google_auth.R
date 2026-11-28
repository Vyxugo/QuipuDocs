# Manage per-user Google Sheets authorization for the local Quipu Shiny app.
# Interactive OAuth is available only from a local RStudio session.

google_is_local_browser <- function(hostname) {
  is.character(hostname) && length(hostname) == 1L &&
    !is.na(hostname) &&
    tolower(hostname) %in% c("localhost", "127.0.0.1", "::1", "[::1]")
}

google_auth_directory <- function() {
  path <- file.path(tools::R_user_dir("QuipuDocs", which = "data"),
                    "google-sheets")
  if (!dir.exists(path) &&
      !isTRUE(dir.create(path, recursive = TRUE,
                         showWarnings = FALSE, mode = "0700")) &&
      !dir.exists(path)) {
    QuipuDocs::abort_quipu("errors.google_credentials_directory")
  }
  try(Sys.chmod(path, mode = "0700"), silent = TRUE)
  path
}

google_token_path <- function() {
  file.path(google_auth_directory(), "token.rds")
}

google_read_token <- function() {
  path <- google_token_path()
  if (!file.exists(path)) return(NULL)
  token <- tryCatch(readRDS(path), error = function(error) NULL)
  if (!inherits(token, "Token2.0")) return(NULL)
  token
}

google_store_token <- function(source) {
  token <- if (inherits(source, "Token2.0")) source else
    tryCatch(readRDS(source), error = function(error) NULL)
  if (!inherits(token, "Token2.0")) {
    QuipuDocs::abort_quipu("errors.google_token_invalid")
  }

  target <- google_token_path()
  temporary <- tempfile("quipu-token-", tmpdir = dirname(target))
  backup <- tempfile("quipu-previous-token-", tmpdir = dirname(target))
  on.exit(unlink(temporary), add = TRUE)

  saved <- tryCatch({
    saveRDS(token, temporary)
    TRUE
  }, error = function(error) FALSE)
  if (!saved || !file.exists(temporary)) {
    QuipuDocs::abort_quipu("errors.google_token_save_failed")
  }
  try(Sys.chmod(temporary, mode = "0600"), silent = TRUE)

  had_previous <- file.exists(target)
  if (had_previous && !file.rename(target, backup)) {
    QuipuDocs::abort_quipu("errors.google_token_replace_failed")
  }
  if (!file.rename(temporary, target)) {
    # Retain the backup for manual recovery if Windows cannot restore it.
    if (had_previous && !file.rename(backup, target)) {
      QuipuDocs::abort_quipu("errors.google_token_restore_failed")
    }
    QuipuDocs::abort_quipu("errors.google_token_save_failed")
  }
  if (had_previous) unlink(backup)
  invisible(token)
}

google_forget_token <- function() {
  path <- google_token_path()
  if (file.exists(path)) {
    unlink(path)
    if (file.exists(path)) {
      QuipuDocs::abort_quipu("errors.google_token_remove_failed")
    }
  }
  invisible(TRUE)
}

google_auth_status <- function(token, verified = FALSE, required = FALSE) {
  if (is.null(token)) {
    return(if (isTRUE(required)) "required" else "disconnected")
  }
  if (isTRUE(required)) return("access_problem")
  if (isTRUE(verified)) "connected" else "saved"
}

google_sanitize_error <- function(error) {
  message <- if (inherits(error, "condition")) {
    conditionMessage(error)
  } else {
    paste(as.character(error), collapse = " ")
  }
  message <- gsub("\033\\[[0-9;]*[[:alpha:]]", "", message, perl = TRUE)
  trimws(message)
}

google_public_api_error <- function(error) {
  message <- google_sanitize_error(error)
  grepl(paste0("api.*not.*enabled|api.*disabled|access.not.configured|",
               "client.*does not have (sufficient )?permission"),
        message, ignore.case = TRUE, perl = TRUE)
}

google_access_error <- function(error) {
  message <- google_sanitize_error(error)
  if (grepl("quota|rate.limit|resource.exhausted|api.*not.*enabled|api.*disabled",
            message, ignore.case = TRUE)) return(FALSE)
  grepl(paste0("\\b(401|403|404)\\b|PERMISSION_DENIED|UNAUTHENTICATED|",
               "insufficient.permission|access.denied|not.found|forbidden|",
               "unauthorized"), message, ignore.case = TRUE, perl = TRUE)
}

google_token_error <- function(error) {
  message <- google_sanitize_error(error)
  grepl(paste0("invalid.grant|invalid.token|invalid.credentials|refresh.token|",
               "token.*expired|token.*revoked|failed.*refresh"),
        message, ignore.case = TRUE, perl = TRUE)
}

google_error_message <- function(error, language = "en") {
  if (inherits(error, "quipu_condition")) {
    return(QuipuDocs::format_quipu_condition(error, language = language))
  }
  message <- google_sanitize_error(error)
  key <- if (google_public_api_error(error)) {
    "errors.google_api_disabled"
  } else if (grepl("quota|rate.limit|resource.exhausted|\\b429\\b",
                   message, ignore.case = TRUE, perl = TRUE)) {
    "errors.google_rate_limited"
  } else if (grepl("sheet.*not found|worksheet.*not found|no.*sheet.*named|out.of.bounds",
                   message, ignore.case = TRUE)) {
    "errors.google_tab_missing"
  } else if (grepl("timeout|timed.out|could.not.resolve|could.not.connect|network|SSL|certificate",
                   message, ignore.case = TRUE)) {
    "errors.google_network_unreachable"
  } else if (google_token_error(error) ||
             grepl("\\b401\\b|UNAUTHENTICATED", message,
                   ignore.case = TRUE, perl = TRUE)) {
    "errors.google_token_expired"
  } else if (grepl("\\b404\\b|NOT_FOUND|requested.entity.was.not.found",
                   message, ignore.case = TRUE, perl = TRUE)) {
    "errors.google_spreadsheet_not_found"
  } else if (google_access_error(error)) {
    "errors.google_access_denied"
  } else {
    "errors.google_read_failed"
  }
  QuipuDocs::translate_quipu(key, language = language)
}

# Extract the token from googlesheets4's request or from a test stub.
google_extract_token <- function(result) {
  token <- if (inherits(result, "Token2.0")) result else
    if (is.list(result)) result[["auth_token"]] else NULL
  if (!inherits(token, "Token2.0")) {
    QuipuDocs::abort_quipu("errors.google_token_invalid")
  }
  token
}

google_authorize_interactive <- function(
    auth_fn = googlesheets4::gs4_auth,
    token_fn = googlesheets4::gs4_token,
    store_fn = google_store_token,
    interactive_fn = interactive) {
  if (!isTRUE(interactive_fn())) {
    QuipuDocs::abort_quipu("errors.google_interactive_required")
  }
  if (!requireNamespace("gargle", quietly = TRUE) ||
      utils::packageVersion("gargle") < "1.7.0") {
    QuipuDocs::abort_quipu("errors.google_gargle_version")
  }
  client_json <- Sys.getenv("QUIPU_GOOGLE_OAUTH_CLIENT_JSON", unset = "")
  if (nzchar(client_json) && !file.exists(client_json)) {
    QuipuDocs::abort_quipu("errors.google_client_file_missing")
  }
  previous <- options(gargle_oauth_client_type = "installed",
                      gargle_oob_default = FALSE)
  on.exit(options(previous), add = TRUE)
  if (nzchar(client_json)) {
    googlesheets4::gs4_auth_configure(path = client_json)
  }
  auth_fn(email = NA, scopes = "spreadsheets.readonly",
          cache = FALSE, use_oob = FALSE)
  token <- google_extract_token(token_fn())
  store_fn(token)
  token
}

google_authorize_cached <- function(
    auth_fn = googlesheets4::gs4_auth,
    token_fn = googlesheets4::gs4_token,
    store_fn = google_store_token,
    interactive_fn = interactive) {
  if (!isTRUE(interactive_fn())) {
    QuipuDocs::abort_quipu("errors.google_rstudio_interactive_required")
  }
  auth_fn(email = TRUE, scopes = "spreadsheets",
          cache = gargle::gargle_oauth_cache(), use_oob = FALSE)
  token <- google_extract_token(token_fn())
  store_fn(token)
  token
}

# Encode an access condition as a language-neutral Quipu error.
google_access_condition <- function(key, kind) {
  stopifnot(kind %in% c("signin_required", "access_denied"))
  message <- QuipuDocs::translate_quipu(key, language = "en")
  structure(
    list(message = message, call = NULL, key = key, parameters = list()),
    class = c(paste0("quipu_google_", kind), "quipu_condition",
              "error", "condition")
  )
}

# A saved identity gets priority; public fallback is restricted to access errors.
google_read_auto <- function(url, sheet, token = NULL,
                             read_fn = QuipuDocs::read_data) {
  if (!is.null(token)) {
    private <- tryCatch(
      read_fn(url, sheet = sheet, private = TRUE, sheets_token = token),
      error = identity
    )
    if (!inherits(private, "error")) {
      return(list(data = private, authenticated = TRUE))
    }
    if (!google_access_error(private) &&
        !google_token_error(private) &&
        !google_public_api_error(private)) stop(private)

    public <- tryCatch(read_fn(url, sheet = sheet, private = FALSE),
                       error = identity)
    if (!inherits(public, "error")) {
      return(list(data = public, authenticated = FALSE))
    }
    if (google_token_error(private)) {
      stop(google_access_condition("errors.google_token_expired",
                                   "access_denied"))
    }
    if (google_access_error(private)) {
      stop(google_access_condition("errors.google_access_denied",
                                   "access_denied"))
    }
    stop(private)
  }
  public <- tryCatch(read_fn(url, sheet = sheet, private = FALSE),
                     error = identity)
  if (!inherits(public, "error")) {
    return(list(data = public, authenticated = FALSE))
  }
  if (google_access_error(public) || google_public_api_error(public)) {
    stop(google_access_condition("errors.google_signin_required",
                                 "signin_required"))
  }
  stop(public)
}

google_list_sheets_auto <- function(url, token = NULL,
    list_fn = function(url, private, token = NULL) {
      if (isTRUE(private)) {
        googlesheets4::gs4_auth(token = token,
                                scopes = "spreadsheets.readonly")
      } else {
        googlesheets4::gs4_deauth()
      }
      googlesheets4::sheet_names(url)
    }) {
  attempt <- function(private) {
    tryCatch(
      normalize_sheet_names(list_fn(
        url, private = private,
        token = if (private) token else NULL
      )),
      error = identity
    )
  }
  if (!is.null(token)) {
    private <- attempt(TRUE)
    if (!inherits(private, "error")) {
      return(list(names = private, authenticated = TRUE))
    }
    if (!google_access_error(private) &&
        !google_token_error(private) &&
        !google_public_api_error(private)) stop(private)
    public <- attempt(FALSE)
    if (!inherits(public, "error")) {
      return(list(names = public, authenticated = FALSE))
    }
    if (google_token_error(private)) {
      stop(google_access_condition("errors.google_token_expired",
                                   "access_denied"))
    }
    stop(private)
  }
  public <- attempt(FALSE)
  if (!inherits(public, "error")) {
    return(list(names = public, authenticated = FALSE))
  }
  if (google_access_error(public) || google_public_api_error(public)) {
    stop(google_access_condition("errors.google_signin_required",
                                 "signin_required"))
  }
  stop(public)
}
