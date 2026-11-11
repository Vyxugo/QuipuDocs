# Phase 8.1.1: certificates get a self-contained workspace. Word's preview
# and the exact ImageMagick exporter remain separate from browser-only editing.
read_studio_file <- function(...) {
  path <- system.file(..., package = "chasqui")
  stopifnot(nzchar(path), file.exists(path))
  paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

test_that("certificate editor has three contextual panes and one exporter", {
  ui <- read_studio_file("app", "ui.R")
  expect_match(ui, 'data-studio-tab` = "objects"', fixed = TRUE)
  expect_match(ui, 'data-studio-tab` = "properties"', fixed = TRUE)
  expect_match(ui, 'data-studio-tab` = "data"', fixed = TRUE)
  expect_match(ui, 'data-studio-pane` = "objects"', fixed = TRUE)
  expect_match(ui, 'data-studio-pane` = "properties"', fixed = TRUE)
  expect_match(ui, 'data-studio-pane` = "data"', fixed = TRUE)
  expect_match(ui, 'id = "studio_sidebar_splitter"', fixed = TRUE)
  expect_match(ui, 'id = "studio_export_toggle"', fixed = TRUE)
  expect_equal(length(gregexpr('checkboxGroupInput("formatos"', ui, fixed = TRUE)[[1L]]), 1L)
  expect_equal(length(gregexpr('id = "ch_studio_export_card"', ui, fixed = TRUE)[[1L]]), 1L)
})

test_that("exact certificate preview is inactive during editing", {
  server <- read_studio_file("app", "server.R")
  expect_match(server,
    'identical(input$studio_mode %||% "edit", "preview")', fixed = TRUE)
  expect_match(server, 'output$vista <- renderImage({', fixed = TRUE)
  expect_match(server, 'chasqui_studio_ack', fixed = TRUE)
  # Keep the Word export and preview pipelines available.
  expect_match(server, 'rellenar_docx(', fixed = TRUE)
  expect_match(server, 'renderizar_imagen(', fixed = TRUE)
})

test_that("browser preserves canvas nodes while the sidebar has its own scroll", {
  js <- read_studio_file("app", "www", "chasqui-studio.js")
  css <- read_studio_file("app", "www", "chasqui.css")
  expect_match(js, 'syncHandles(node, el.id === selected)', fixed = TRUE)
  expect_match(js, 'pendingCommit', fixed = TRUE)
  expect_match(js, 'chasqui_studio_ack', fixed = TRUE)
  expect_match(js, 'switchTab', fixed = TRUE)
  expect_match(js, 'startSidebarResize', fixed = TRUE)
  expect_false(grepl('stage.replaceChildren()', js, fixed = TRUE))
  expect_match(css, 'position:relative; top:auto;', fixed = TRUE)
  expect_match(css, '.ch-studio-sidebar-body {flex:1 1 auto;', fixed = TRUE)
  expect_match(css, 'body.ch-studio-image-active .ch-studio-export.is-studio-drawer', fixed = TRUE)
})
