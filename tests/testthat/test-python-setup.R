# These tests never download Python or dxpdf.

test_that("managed dxpdf selection is isolated from system Python", {
  directory <- tempfile("quipu_dxpdf_config_")
  dir.create(directory)
  old <- options(quipu.dxpdf_config_dir = directory)
  on.exit(options(old), add = TRUE)
  path <- QuipuDocs:::.dxpdf_config_file()
  expect_identical(QuipuDocs:::.dxpdf_managed_python(), "")

  # A saved interpreter is only selected while its executable exists.
  executable <- tempfile("quipu_test_python_")
  file.create(executable)
  on.exit(unlink(executable), add = TRUE)
  writeLines(executable, path)
  expected <- normalizePath(executable, winslash = "/", mustWork = TRUE)
  expect_identical(QuipuDocs:::.dxpdf_managed_python(), expected)
  interpreter <- QuipuDocs:::.find_dxpdf_python()
  expect_identical(interpreter$command, expected)
  expect_length(interpreter$prefix, 0L)

  unlink(executable)
  expect_identical(QuipuDocs:::.dxpdf_managed_python(), "")
})

test_that("setup refuses invalid timeouts without launching a process", {
  for (value in list(0, -1, NA_real_, Inf, "five", c(2, 3))) {
    expect_error(QuipuDocs::setup_dxpdf(timeout = value))
  }
})

test_that("offline-safe package contains the separate installer script", {
  script <- system.file("python", "setup_dxpdf.R", package = "QuipuDocs")
  if (!nzchar(script)) script <- file.path("inst", "python", "setup_dxpdf.R")
  expect_true(file.exists(script))
  source <- readLines(script, warn = FALSE)
  expect_true(any(grepl("RETICULATE_USE_MANAGED_VENV", source, fixed = TRUE)))
  expect_true(any(grepl("py_require", source, fixed = TRUE)))
})

test_that("Python setup is an explicit Word settings action", {
  ui <- paste(readLines(.quipu_app_file("ui.R"), warn = FALSE), collapse = "\n")
  server <- paste(readLines(.quipu_app_file("modules", "server", "pdf_settings.R"),
                            warn = FALSE), collapse = "\n")
  expect_true(grepl('actionButton("qp_pdf_setup"', ui, fixed = TRUE))
  expect_true(grepl("input$qp_pdf_setup", server, fixed = TRUE))
  expect_true(grepl("local_addin", server, fixed = TRUE))
})
