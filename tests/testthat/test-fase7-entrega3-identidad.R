# Entrega 3: identidad de archivos, sin romper contratos internos históricos.

test_that("los recursos web usan el prefijo quipu", {
  app <- system.file("app", package = "quipu")
  archivos <- c("quipu.css", "quipu.js", "quipu-pdf.js",
                "quipu-studio.js")
  expect_true(all(file.exists(file.path(app, "www", archivos))))
  expect_false(any(file.exists(file.path(app, "www", sub("^quipu", "chasqui", archivos)))))
  ui <- paste(readLines(file.path(app, "ui.R"), warn = FALSE), collapse = "\n")
  for (f in archivos) expect_match(ui, f, fixed = TRUE)
})

test_that("las rutas de navegación apuntan al repositorio de Quipu", {
  ui <- paste(readLines(system.file("app", "ui.R", package = "quipu"),
                        warn = FALSE), collapse = "\n")
  expect_match(ui, "https://github.com/Vyxugo/quipu", fixed = TRUE)
  expect_false(grepl("github.com/Vyxugo/chasqui", ui, fixed = TRUE))
})

test_that("se mantienen los contratos públicos y las credenciales existentes", {
  expect_true(all(c("quipu", "chasqui", "chasqui_ejemplos") %in%
                  getNamespaceExports("quipu")))
  google <- paste(readLines(system.file("app", "google-auth.R", package = "quipu"),
                            warn = FALSE), collapse = "\n")
  expect_match(google, 'tools::R_user_dir("chasqui", which = "data")', fixed = TRUE)
})
