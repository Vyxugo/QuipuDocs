# Shared test helpers for the installed Quipu package.

.quipu_app_file <- function(...) {
  system.file("app", ..., package = "QuipuDocs", mustWork = TRUE)
}

.quipu_app_text <- function(...) {
  paste(readLines(.quipu_app_file(...), warn = FALSE, encoding = "UTF-8"),
        collapse = "\n")
}

.quipu_internal <- function(name) {
  getFromNamespace(name, ns = "QuipuDocs")
}

.quipu_example <- function(name) {
  system.file("templates", name, package = "QuipuDocs", mustWork = TRUE)
}

.expect_app_file <- function(...) {
  expect_true(file.exists(.quipu_app_file(...)))
}

.expect_app_contract <- function(path, tokens) {
  source <- .quipu_app_text(path)
  for (token in tokens) {
    expect_true(grepl(token, source, fixed = TRUE),
                info = paste(path, "must provide", token))
  }
}

.expect_module_contract <- function(module, tokens = character()) {
  path <- c("modules", "server", paste0(module, ".R"))
  expect_true(file.exists(do.call(.quipu_app_file, as.list(path))))
  if (length(tokens)) {
    source <- do.call(.quipu_app_text, as.list(path))
    for (token in tokens) {
      expect_true(grepl(token, source, fixed = TRUE),
                  info = paste(module, "must use", token))
    }
  }
}

.quipu_element <- function(text = "{{name}}", ...) {
  QuipuDocs::new_certificate_element(text, ...)
}
