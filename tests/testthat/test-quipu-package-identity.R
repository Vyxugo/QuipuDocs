# Quipu regression tests use the definitive API and contracts.

test_that("Quipu uses one public application identity", {
  expect_equal(
    unname(getNamespaceName(asNamespace("quipu"))),
    "quipu"
  )
  expect_true("quipu" %in% getNamespaceExports("quipu"))
  expect_false("chasqui" %in% getNamespaceExports("quipu"))
})
