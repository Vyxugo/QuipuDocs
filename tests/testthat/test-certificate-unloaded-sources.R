# The certificate example must work before any spreadsheet has been loaded.

test_that("certificate fields default to manual without a data table", {
  suggest <- .quipu_internal(".studio_suggest_sources")
  initialize <- .quipu_internal(".studio_initial_sources")
  effective <- .quipu_internal(".studio_effective_source")
  fields <- c("participante", "rol", "fecha")

  mapped <- suggest(fields, NULL)
  expect_identical(names(mapped), fields)
  expect_identical(unname(mapped), rep("__manual__", length(fields)))
  expect_identical(suggest(NULL, NULL), setNames(character(), character()))

  sources <- initialize(fields, NULL)
  expect_identical(names(sources), fields)
  expect_true(all(vapply(sources, identical, logical(1), "__manual__")))
  expect_identical(effective("participante", list(), NULL), "__manual__")
})

test_that("certificate source mapping updates after data becomes available", {
  suggest <- .quipu_internal(".studio_suggest_sources")
  initialize <- .quipu_internal(".studio_initial_sources")
  fields <- c("participante", "rol")
  no_data <- initialize(fields, NULL)
  with_data <- initialize(fields, c("nombre", "rol"), current = no_data)
  expect_identical(with_data$participante, "nombre")
  expect_identical(with_data$rol, "rol")
})

test_that("source suggestions preserve their field keys", {
  suggest <- .quipu_internal(".studio_suggest_sources")
  mapped <- suggest("Participante", NULL)
  expect_identical(names(mapped), "Participante")
  expect_identical(unname(mapped), "__manual__")
})
