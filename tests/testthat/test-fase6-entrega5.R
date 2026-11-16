test_that("fase6 entrega5 conserva entradas reactivas de plantillas", {
  app <- system.file("app", package = "quipu")
  ui <- paste(readLines(file.path(app, "ui.R"), warn = FALSE), collapse = "\n")
  expect_match(ui, 'fileInput("up_docx"', fixed = TRUE)
  expect_match(ui, 'fileInput("up_img"', fixed = TRUE)
  expect_match(ui, 'id = "qp_word_upload"', fixed = TRUE)
  expect_match(ui, 'id = "qp_cert_upload"', fixed = TRUE)
  expect_match(ui, 'tags$script(src = "quipu-templates.js")', fixed = TRUE)
  matches <- gregexpr('numericInput("fila_prev"', ui, fixed = TRUE)[[1]]
  expect_equal(sum(matches > 0), 1L)
  for (id in c("studio_zoom_out", "studio_zoom_in", "studio_zoom_fit", "studio_zoom_100")) {
    expect_match(ui, paste0('id = "', id, '"'), fixed=TRUE)
  }
})

test_that("fase6 entrega5 aisla fila y zoom de formato deshabilitable", {
  app <- system.file("app", package = "quipu")
  ui <- paste(readLines(file.path(app, "ui.R"), warn = FALSE), collapse = "\n")
  command <- regexpr('div(class = "qp-certificate-commandrow"', ui, fixed=TRUE)[1]
  fmt <- regexpr('div(class = "ch-studio-formatbar"', ui, fixed=TRUE)[1]
  row <- regexpr('div(class = "ch-studio-canvas-head"', ui, fixed=TRUE)[1]
  grid <- regexpr('div(class = "ch-studio-grid"', ui, fixed=TRUE)[1]
  expect_true(command > 0 && command < fmt && fmt < row && row < grid)
  css <- paste(readLines(file.path(app, "www", "quipu.css"), warn = FALSE), collapse="\n")
  expect_match(css, '.qp-certificate-commandrow .ch-studio-formatbar', fixed=TRUE)
  expect_match(css, '.qp-template-upload .shiny-file-input-progress', fixed=TRUE)
  js <- readLines(file.path(app, "www", "quipu-templates.js"), warn=FALSE)
  expect_true(any(grepl('shiny:inputchanged', js, fixed=TRUE)))
  expect_true(any(grepl('clearTimeout', js, fixed=TRUE)))
})
