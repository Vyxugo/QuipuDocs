# Quipu regression tests use the definitive API and contracts.

test_that("Certificate elements round-trip under schema version three", {
  item <- .quipu_element("{{name}}", x = 22.5, y = 31.25)
  file <- tempfile(fileext = ".json")
  quipu::save_design(list(item), file)
  restored <- quipu::read_design(file)
  expect_identical(restored[[1L]]$id, item$id)
  expect_equal(restored[[1L]]$x, 22.5)
})

test_that("Certificate design explicitly rejects duplicate object identities", {
  item <- .quipu_element("Hello")
  file <- tempfile(fileext = ".json")
  expect_error(quipu::save_design(list(item, item), file))
})

test_that("Certificate design allows text alignments without changing coordinates", {
  for (align in c("left", "center", "right", "justify")) {
    item <- .quipu_element("Example", alignment = align, x = 17.5)
    expect_identical(item$alignment, align)
    expect_equal(item$x, 17.5)
  }
})
