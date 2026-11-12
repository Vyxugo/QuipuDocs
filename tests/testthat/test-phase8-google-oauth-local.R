# Regression tests: OAuth is explicit and interactive from local RStudio.
read_app_oauth <- function(file) {
  paste(readLines(system.file("app", file, package = "chasqui"),
                  warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("Google Sheets imports never open interactive auth during loading", {
  server <- read_app_oauth("server.R")
  helper <- read_app_oauth("google-auth.R")
  expect_match(server, 'ch_google_read_auto(input$url, hoja = hoja_val(), token = token)',
    fixed = TRUE)
  expect_match(server, 'google_auth_required(TRUE)', fixed = TRUE)
  expect_match(helper, 'privada = FALSE', fixed = TRUE)
  expect_match(helper, 'privada = TRUE', fixed = TRUE)
  expect_match(helper, 'sheets_token = token', fixed = TRUE)
  expect_identical(formals(leer_datos)$sheets_token, NULL)
  expect_match(paste(deparse(body(leer_datos)), collapse = "\n"), "gs4_auth", fixed = TRUE)
})

test_that("Google sign-in uses the interactive local RStudio session", {
  ui <- read_app_oauth("ui.R")
  helper <- read_app_oauth("google-auth.R")
  server <- read_app_oauth("server.R")
  expect_match(ui, 'uiOutput("google_login_ui")', fixed = TRUE)
  expect_false(grepl('checkboxInput("privada"', ui, fixed = TRUE))
  expect_false(grepl('input$privada', server, fixed = TRUE))
  expect_match(server, 'observeEvent(input$google_connect', fixed = TRUE)
  expect_match(server, 'observeEvent(input$google_disconnect', fixed = TRUE)
  expect_false(grepl('observeEvent(input$google_cancel', server, fixed = TRUE))
  expect_match(server, 'session$onFlushed(function()', fixed = TRUE)
  expect_match(server, 'ch_google_authorize_interactive()', fixed = TRUE)
  expect_false(grepl('callr::r_bg(', helper, fixed = TRUE))
  expect_match(helper, 'email = NA, scopes = "spreadsheets.readonly"', fixed = TRUE)
  expect_match(helper, 'cache = FALSE, use_oob = FALSE', fixed = TRUE)
  expect_match(helper, 'ch_google_forget_token', fixed = TRUE)
  expect_match(helper, 'ch_google_local_browser', fixed = TRUE)
  expect_match(server, 'output$google_login_ui <- renderUI', fixed = TRUE)
  expect_match(server, 'ch_google_read_token()', fixed = TRUE)
  expect_match(server, 'ch_google_store_token(token)', fixed = TRUE)
  expect_false(grepl('circle-user-round', server, fixed = TRUE))
})

test_that("interactive auth handles success and no-RStudio safely without network", {
  env <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"), envir = env)
  fake <- structure(list(), class = "Token2.0")
  called <- FALSE
  stored <- NULL
  authorize <- function(...) called <<- TRUE
  save <- function(token) stored <<- token

  expect_error(env$ch_google_authorize_interactive(
    auth_fn = authorize, token_fn = function() fake,
    store_fn = save, interactive_fn = function() FALSE),
    "interactive local RStudio")
  expect_false(called)

  if (requireNamespace("gargle", quietly = TRUE) &&
      utils::packageVersion("gargle") >= "1.7.0" &&
      !nzchar(Sys.getenv("CHASQUI_GOOGLE_OAUTH_CLIENT_JSON", ""))) {
    expect_identical(env$ch_google_authorize_interactive(
      auth_fn = authorize, token_fn = function() fake,
      store_fn = save, interactive_fn = function() TRUE), fake)
    expect_true(called)
    expect_identical(stored, fake)

    # googlesheets4::gs4_token() returns an httr request, not Token2.0.
    stored <- NULL
    wrapped <- structure(list(auth_token = fake), class = "request")
    expect_identical(env$ch_google_authorize_interactive(
      auth_fn = authorize, token_fn = function() wrapped,
      store_fn = save, interactive_fn = function() TRUE), fake)
    expect_identical(stored, fake)
  }
  expect_error(env$ch_google_store_token(list()), "usable authorization token")

  # The helper must store the token under a dedicated local path, not Git.
  token_path <- tempfile("chasqui-oauth-test-", fileext = ".rds")
  env$ch_google_token_file <- function() token_path
  on.exit(unlink(token_path), add = TRUE)
  expect_identical(env$ch_google_store_token(fake), fake)
  expect_identical(env$ch_google_read_token(), fake)
  # A fresh app session can read the file without re-running OAuth.
  second_session <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"),
             envir = second_session)
  second_session$ch_google_token_file <- function() token_path
  expect_identical(second_session$ch_google_read_token(), fake)
  env$ch_google_forget_token()
  expect_false(file.exists(token_path))
})

test_that("local-only rule rejects remote hosts and never exposes local credentials", {
  helper_env <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"), envir = helper_env)
  expect_true(helper_env$ch_google_local_browser("localhost"))
  expect_true(helper_env$ch_google_local_browser("127.0.0.1"))
  expect_false(helper_env$ch_google_local_browser("example.org"))
  expect_false(helper_env$ch_google_local_browser(NULL))
  expect_false(helper_env$ch_google_local_browser(NA_character_))
  ui <- read_app_oauth("ui.R")
  expect_false(grepl('fileInput("google_token"', ui, fixed = TRUE))
  expect_match(ui, 'class = "ch-data-summary-row"', fixed = TRUE)
})

test_that("automatic access prefers saved identity and never needs a new browser login", {
  env <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"), envir = env)
  token <- structure(list(), class = "Token2.0")
  calls <- character()
  reader <- function(url, hoja, privada = FALSE, sheets_token = NULL) {
    calls <<- c(calls, if (privada) "private" else "public")
    if (privada) {
      expect_identical(sheets_token, token)
      return(data.frame(nombre = "Ana"))
    }
    stop("Client error: (403) PERMISSION_DENIED")
  }
  result <- env$ch_google_read_auto("sheet-url", 1, token, reader)
  expect_true(result$authenticated)
  expect_equal(result$data$nombre, "Ana")
  expect_equal(calls, "private")

  calls <- character()
  expect_error(env$ch_google_read_auto("sheet-url", 1, NULL, reader),
               class = "ch_google_signin_required")
  expect_equal(calls, "public")

  calls <- character()
  public_reader <- function(url, hoja, privada = FALSE, sheets_token = NULL) {
    calls <<- c(calls, if (privada) "private" else "public")
    data.frame(nombre = "Luis")
  }
  public <- env$ch_google_read_auto("sheet-url", 1, NULL, public_reader)
  expect_false(public$authenticated)
  expect_equal(calls, "public")
})

test_that("a denied shared sheet is not misreported as an OAuth API problem", {
  env <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"), envir = env)
  token <- structure(list(), class = "Token2.0")
  calls <- character()
  denied <- function(url, hoja, privada = FALSE, sheets_token = NULL) {
    calls <<- c(calls, if (privada) "private" else "public")
    if (privada) stop("Client error: (403) PERMISSION_DENIED")
    stop("Client error: (403) API has not been enabled for project")
  }
  err <- tryCatch(env$ch_google_read_auto("sheet-url", 1, token, denied),
                  error = identity)
  expect_s3_class(err, "ch_google_access_denied")
  expect_equal(calls, c("private", "public"))
  expect_match(env$ch_google_error_message(err), "Viewer access", fixed = TRUE)
  expect_false(grepl("OAuth client", env$ch_google_error_message(err),
                     fixed = TRUE))

  # A freshly shared document can be read immediately if the account has access.
  calls <- character()
  shared <- function(url, hoja, privada = FALSE, sheets_token = NULL) {
    calls <<- c(calls, if (privada) "private" else "public")
    if (privada) return(data.frame(nombre = "Ana"))
    stop("(403) API has not been enabled")
  }
  got <- env$ch_google_read_auto("sheet-url", 1, token, shared)
  expect_true(got$authenticated)
  expect_equal(calls, "private")
})

test_that("anonymous access is tried after account denial or expired token", {
  env <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"), envir = env)
  token <- structure(list(), class = "Token2.0")
  calls <- character()
  public_reader <- function(url, hoja, privada = FALSE, sheets_token = NULL) {
    calls <<- c(calls, if (privada) "private" else "public")
    if (privada) stop("(403) PERMISSION_DENIED")
    data.frame(nombre = "Public")
  }
  result <- env$ch_google_read_auto("sheet-url", 1, token, public_reader)
  expect_false(result$authenticated)
  expect_equal(calls, c("private", "public"))

  expired <- function(url, hoja, privada = FALSE, sheets_token = NULL) {
    if (privada) stop("invalid_grant: token revoked")
    stop("(403) API has not been enabled")
  }
  err <- tryCatch(env$ch_google_read_auto("sheet-url", 1, token, expired),
                  error = identity)
  expect_s3_class(err, "ch_google_access_denied")
  expect_match(env$ch_google_error_message(err), "Change account", fixed = TRUE)

  calls <- character()
  network <- function(url, hoja, privada = FALSE, sheets_token = NULL) {
    calls <<- c(calls, if (privada) "private" else "public")
    stop("network timeout")
  }
  expect_error(env$ch_google_read_auto("sheet-url", 1, token, network),
               "network timeout")
  expect_equal(calls, "private")
})

test_that("anonymous API failure suggests sign-in instead of blaming OAuth", {
  env <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"),
             envir = env)
  calls <- character()
  reader <- function(url, hoja, privada = FALSE, sheets_token = NULL) {
    calls <<- c(calls, if (privada) "private" else "public")
    if (privada) return(data.frame(nombre = "Ana"))
    stop("(403) API has not been enabled for project")
  }
  error <- tryCatch(env$ch_google_read_auto("sheet-url", 1, NULL, reader),
                    error = identity)
  expect_s3_class(error, "ch_google_signin_required")
  expect_match(env$ch_google_error_message(error), "Connect with Google",
               fixed = TRUE)
  expect_equal(calls, "public")
})

test_that("RStudio cache is reused only by an explicit user action", {
  env <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"),
    envir = env)
  token <- structure(list(), class = "Token2.0")
  args <- NULL
  saved <- NULL
  auth <- function(...) args <<- list(...)
  result <- env$ch_google_authorize_cached(
    auth_fn = auth, token_fn = function() list(auth_token = token),
    store_fn = function(t) saved <<- t, interactive_fn = function() TRUE)
  expect_identical(result, token)
  expect_identical(saved, token)
  expect_true(isTRUE(args$email))
  expect_identical(args$scopes, "spreadsheets")
  expect_error(env$ch_google_authorize_cached(
    auth_fn = auth, token_fn = function() token,
    store_fn = function(t) saved <<- t, interactive_fn = function() FALSE),
    "interactive local RStudio")
  server <- read_app_oauth("server.R")
  expect_match(server, 'actionButton("google_rstudio",', fixed = TRUE)
  expect_match(server, 'ch_google_authorize_cached()', fixed = TRUE)
  expect_match(server, 'had_private_data <- shiny::isolate(google_loaded_private())', fixed = TRUE)
})

test_that("disconnect always leaves a visible way to reconnect", {
  server <- read_app_oauth("server.R")
  expect_match(server, 'state <- ch_google_auth_status(token, verified = verified, required = needed)',
    fixed = TRUE)
  expect_match(server, 'actionButton("google_connect",', fixed = TRUE)
  expect_false(grepl('if (is.null(token) && !isTRUE(needed))', server, fixed = TRUE))
  expect_match(server, 'google_token(NULL)', fixed = TRUE)
  expect_match(server, 'google_verified(FALSE)', fixed = TRUE)
  expect_match(server, 'googlesheets4::gs4_deauth()', fixed = TRUE)
  expect_match(server, 'ch_google_forget_token()', fixed = TRUE)
  # onFlushed callbacks do not run as reactive observers. Without isolate(),
  # Change account can terminate the Shiny session with a reactive-context error.
  expect_match(server, 'had_private_data <- shiny::isolate(google_loaded_private())',
    fixed = TRUE)
  expect_match(server, 'if (isTRUE(had_private_data)) rv$datos <- NULL',
    fixed = TRUE)
  expect_match(server, 'session$isClosed()', fixed = TRUE)
  expect_match(server, 'interrupt = identity', fixed = TRUE)
})

test_that("saved credentials are distinct from a verified active session", {
  env <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"),
    envir = env)
  token <- structure(list(), class = "Token2.0")
  expect_identical(env$ch_google_auth_status(NULL), "disconnected")
  expect_identical(env$ch_google_auth_status(NULL, required = TRUE), "required")
  expect_identical(env$ch_google_auth_status(token), "saved")
  expect_identical(env$ch_google_auth_status(token, verified = TRUE), "connected")
  expect_identical(env$ch_google_auth_status(token, verified = TRUE,
    required = TRUE), "access_problem")
  # Disconnect removes the local file, so a new Shiny session cannot reload it.
  token_file <- tempfile("chasqui-logout-")
  env$ch_google_token_file <- function() token_file
  on.exit(unlink(token_file), add = TRUE)
  env$ch_google_store_token(token)
  expect_true(file.exists(token_file))
  env$ch_google_forget_token()
  expect_null(env$ch_google_read_token())
  expect_false(file.exists(token_file))
  expect_true(env$ch_google_forget_token())
})

test_that("Google errors are short and ANSI-free", {
  env <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"),
    envir = env)
  color_error <- simpleError(paste0("\033[38;5;255mClient error: (403) PERMISSION_DENIED",
                                    "\033[39m"))
  expect_false(grepl("\033", env$ch_google_clean_error(color_error),
                     fixed = TRUE))
  msg <- env$ch_google_error_message(color_error)
  expect_match(msg, "sharing permissions", fixed = TRUE)
  expect_false(grepl("PERMISSION_DENIED", msg, fixed = TRUE))
  expect_match(env$ch_google_error_message(simpleError("(429) RESOURCE_EXHAUSTED quota")),
               "limit reached", fixed = TRUE)
  expect_match(env$ch_google_error_message(simpleError("(403) API has not been enabled")),
               "Can't access Google Sheets", fixed = TRUE)
  expect_match(env$ch_google_error_message(simpleError("network timeout")),
               "internet connection", fixed = TRUE)
  expect_match(env$ch_google_error_message(simpleError("internal odd error")),
               "Could not load", fixed = TRUE)
  error <- env$ch_google_access_condition("Connect with Google", "ch_google_signin_required")
  expect_identical(env$ch_google_error_message(error), "Connect with Google")
  server <- read_app_oauth("server.R")
  expect_match(server, 'data_error(ch_google_error_message(r))', fixed = TRUE)
})

# A successful OAuth handshake alone must never show a verified connection.
test_that("Google status is verified only after successful authenticated data read", {
  env <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"), envir = env)
  token <- structure(list(), class = "Token2.0")
  expect_equal(env$ch_google_auth_status(token, verified = FALSE), "saved")
  expect_equal(env$ch_google_auth_status(token, verified = TRUE), "connected")
  server <- read_app_oauth("server.R")
  marker <- paste0("google_token(result)", "\n",
                   "      # OAuth completion confirms authorization, not successful Sheets access.", "\n",
                   "      google_verified(FALSE)")
  found <- gregexpr(marker, server, fixed = TRUE)[[1L]]
  expect_equal(length(found[found > 0L]), 2L)
  expect_match(server, 'if (isTRUE(result$authenticated)) {\n          google_verified(TRUE)',
               fixed = TRUE)
})
