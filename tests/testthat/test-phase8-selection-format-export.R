# Regression for stable certificate inspector, format ribbon and export drawer.

test_that("canvas selection synchronizes the Shiny Properties condition", {
  js <- paste(readLines(system.file("app", "www", "chasqui-studio.js",
    package = "chasqui"), warn = FALSE), collapse = "\n")
  server <- paste(readLines(system.file("app", "server.R",
    package = "chasqui"), warn = FALSE), collapse = "\n")
  expect_match(js, "Shiny.setInputValue('el_sel', el.id", fixed = TRUE)
  expect_match(js, "Shiny.setInputValue('el_sel', ''", fixed = TRUE)
  expect_match(server, 'updateRadioButtons(session, "el_sel", selected = current_id)',
    fixed = TRUE)
  expect_match(server, 'identical(a$kind, "deselect")', fixed = TRUE)
})

test_that("format bar stays mounted while controls are disabled", {
  js <- paste(readLines(system.file("app", "www", "chasqui-studio.js",
    package = "chasqui"), warn = FALSE), collapse = "\n")
  css <- paste(readLines(system.file("app", "www", "chasqui.css",
    package = "chasqui"), warn = FALSE), collapse = "\n")
  expect_match(js, "toolbar.classList.add('is-visible')", fixed = TRUE)
  expect_match(js, 'control.disabled = !el', fixed = TRUE)
  expect_match(css, 'body.ch-studio-image-active .ch-studio-formatbar', fixed = TRUE)
})

test_that("export panel reserves space and original JSON controls remain", {
  js <- paste(readLines(system.file("app", "www", "chasqui-studio.js",
    package = "chasqui"), warn = FALSE), collapse = "\n")
  css <- paste(readLines(system.file("app", "www", "chasqui.css",
    package = "chasqui"), warn = FALSE), collapse = "\n")
  ui <- paste(readLines(system.file("app", "ui.R", package = "chasqui"),
    warn = FALSE), collapse = "\n")
  expect_match(js, "classList.toggle('ch-studio-export-open'", fixed = TRUE)
  expect_match(css, '.ch-studio-export.is-studio-drawer', fixed = TRUE)
  for (id in c('up_diseno', 'studio_up_config', 'studio_dl_config', 'dl_diseno',
               'generar', 'dl_zip', 'dl_uno'))
    expect_match(ui, paste0('"', id, '"'), fixed = TRUE)
})
