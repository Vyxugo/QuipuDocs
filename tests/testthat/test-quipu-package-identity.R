# Quipu regression tests use the definitive API and contracts.

test_that("Quipu uses one public application identity", {
  expect_equal(
    unname(getNamespaceName(asNamespace("QuipuDocs"))),
    "QuipuDocs"
  )
  expect_true("quipu" %in% getNamespaceExports("QuipuDocs"))
  expect_false("chasqui" %in% getNamespaceExports("QuipuDocs"))
})
