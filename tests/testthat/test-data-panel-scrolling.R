# Quipu regression tests use the definitive API and contracts.

test_that("Data views expose independent scrolling controls", {
  .expect_module_contract("data_preview")
  .expect_app_file("www", "quipu-data.js")
  expect_true(grepl("overflow", .quipu_app_text("www", "quipu.css"), fixed = TRUE))
})

test_that("The data panel scrolling controls remain addressable", {
  ui <- .quipu_app_text("ui.R")
  expect_true(grepl("tabla", ui, fixed = TRUE))
  expect_true(grepl("tabla_manual", ui, fixed = TRUE))
})


test_that("Data's horizontal scrollbar is mouse-accessible without disabling touchpad gestures", {
  preview <- .quipu_app_text("modules", "server", "data_preview.R")
  css <- .quipu_app_text("www", "quipu.css")
  js <- .quipu_app_text("www", "quipu-data.js")

  expect_match(preview, "scrollX = TRUE", fixed = TRUE)
  expect_match(css,
    ".qp-data-page .qp-data-preview .qp-data-table-area .dataTables_scrollBody::-webkit-scrollbar-thumb",
    fixed = TRUE)
  expect_match(css, "height: 12px; /* Chrome/Edge", fixed = TRUE)
  expect_match(css, "scrollbar-color: #64879b #edf3f6;", fixed = TRUE)
  expect_match(js, "columns.adjust()", fixed = TRUE)
})
