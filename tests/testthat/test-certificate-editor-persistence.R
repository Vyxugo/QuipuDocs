test_that("Independent image sources survive deletion and restoration", {
  image <- new_certificate_element("{{imagen}}", type = "image",
    source_column = "foto", id = "photo_one")
  logo <- new_certificate_element("{{imagen}}", type = "image",
    source_column = "logo", id = "photo_two")
  elements <- list(image, logo)
  removed <- .quipu_internal(".remove_design_element")(elements, image$id)
  expect_length(removed, 1L)
  restored <- .quipu_internal(".normalize_design_elements")(
    append(removed, list(image), after = 0L))
  expect_equal(restored[[1L]]$source_column, "foto")
  expect_equal(restored[[2L]]$source_column, "logo")
  expect_equal(restored[[1L]]$text, "{{imagen}}")
})

test_that("A saved design snapshot is independent from later edits", {
  element <- new_certificate_element("Original", id = "cert_title")
  current <- list(element)
  snapshot <- current
  current <- .quipu_internal(".update_design_element")(
    current, element$id, list(text = "Later edit"), expected_revision = 0L)
  destination <- tempfile(fileext = ".json")
  save_design(snapshot, destination)
  saved <- read_design(destination)
  expect_equal(saved[[1L]]$text, "Original")
  expect_equal(current[[1L]]$text, "Later edit")
  expect_equal(saved[[1L]]$revision, 0L)
  expect_equal(current[[1L]]$revision, 1L)
})

test_that("Server snapshot and action replay contracts remain connected", {
  path <- system.file("app", package = "QuipuDocs")
  server <- paste(readLines(file.path(path, "server.R"), warn = FALSE), collapse = "\n")
  objects <- paste(readLines(file.path(path,"modules", "server",
    "certificate_objects.R"), warn = FALSE), collapse = "\n")
  generation <- paste(readLines(file.path(path,"modules", "server",
    "document_generation.R"), warn = FALSE), collapse = "\n")
  expect_match(server, "studio_export_snapshot\\(snapshot\\)")
  expect_match(server, "observeEvent\\(input\\$studio_sync_probe")
  expect_match(objects, 'identical\\(action\\$kind, "restore"\\)')
  expect_match(generation, "snapshot\\$elements")
  # The export request freezes the confirmed Studio snapshot before any
  # layout warning dialog. Confirmed exports retain that same design.
  expect_match(generation, "confirmed_snapshot = !is.null(snapshot)", fixed = TRUE)
  expect_match(generation, "qp_layout_pending(request)", fixed = TRUE)
  expect_match(generation, "if (isTRUE(request$confirmed_snapshot))", fixed = TRUE)
  expect_match(generation, "result$certificate_snapshot <- request$design",
    fixed = TRUE)
})
