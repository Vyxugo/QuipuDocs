# Friendly, English-only Google Sheets errors. No network or OAuth needed.
test_that("Google Sheets errors explain how to resolve access issues", {
  env <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"),
             envir = env)
  formatted <- env$ch_google_error_message

  expect_match(formatted(simpleError("(403) PERMISSION_DENIED")),
               "sharing permissions", fixed = TRUE)
  expect_match(formatted(simpleError("(404) NOT_FOUND")),
               "Viewer access", fixed = TRUE)
  expect_match(formatted(simpleError("(401) UNAUTHENTICATED")),
               "Change account", fixed = TRUE)
  expect_match(formatted(simpleError("invalid_grant: token expired")),
               "Change account", fixed = TRUE)
  expect_match(formatted(simpleError("Worksheet 'Data' not found")),
               "selected sheet tab", fixed = TRUE)
  expect_match(formatted(simpleError("(403) API has not been enabled")),
               "Can't access Google Sheets", fixed = TRUE)
  expect_match(formatted(simpleError("network timeout")),
               "internet connection", fixed = TRUE)
  expect_match(formatted(simpleError("(429) quota exceeded")),
               "limit reached", fixed = TRUE)

  raw <- simpleError(paste0("\033[31m", "(403) PERMISSION_DENIED", "\033[39m"))
  expect_false(grepl("\033", formatted(raw), fixed = TRUE))
  expect_false(grepl("PERMISSION_DENIED", formatted(raw), fixed = TRUE))
})

test_that("private read distinguishes missing access from expired authorization", {
  env <- new.env(parent = baseenv())
  sys.source(system.file("app", "google-auth.R", package = "chasqui"),
             envir = env)
  token <- structure(list(), class = "Token2.0")
  denied <- function(url, hoja, privada = FALSE, sheets_token = NULL) {
    stop("(403) PERMISSION_DENIED")
  }
  access_error <- tryCatch(env$ch_google_read_auto("url", 1, token, denied),
                           error = identity)
  expect_s3_class(access_error, "ch_google_access_denied")
  expect_match(env$ch_google_error_message(access_error),
               "Viewer access", fixed = TRUE)

  expired <- function(url, hoja, privada = FALSE, sheets_token = NULL) {
    if (privada) stop("invalid_grant: token revoked")
    stop("(403) PERMISSION_DENIED")
  }
  token_error <- tryCatch(env$ch_google_read_auto("url", 1, token, expired),
                          error = identity)
  expect_s3_class(token_error, "ch_google_access_denied")
  expect_match(env$ch_google_error_message(token_error),
               "Change account", fixed = TRUE)
})
