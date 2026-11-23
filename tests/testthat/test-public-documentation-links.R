# Quipu regression tests use the definitive API and contracts.

test_that("Public package entrypoints and bundled reference files are discoverable", {
  expect_true(is.function(quipu::quipu))
  expect_true(is.function(quipu::quipu_examples))
  expect_true(dir.exists(.quipu_example("")))
})
