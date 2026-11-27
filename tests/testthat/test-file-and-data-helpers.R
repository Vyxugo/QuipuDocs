test_that("Uploaded CSV data preserve identifiers and reject duplicate columns", {
  file <- tempfile(fileext = ".csv")
  writeLines(c("Code,Name", "00190,Ana"), file, useBytes = TRUE)
  result <- QuipuDocs::read_data(file)
  expect_identical(result$Code[[1L]], "00190")
  expect_error(QuipuDocs::validate_data(
    data.frame(A = 1, a = 2, check.names = FALSE), c("a")))
})

test_that("A literal NA in CSV remains text rather than becoming a missing record", {
  file <- tempfile(fileext = ".csv")
  writeLines(c("ID,Value", "0007,NA"), file)
  data <- QuipuDocs::read_data(file)
  expect_identical(data$Value[[1L]], "NA")
})

test_that("Row values preserve normalized keys, positions and bilingual dates", {
  data <- data.frame(Name = c("Ana", "Luis"), check.names = FALSE)
  value <- QuipuDocs::row_values(data, 2L, language = "es")
  expect_identical(value$name, "Luis")
  expect_identical(value$n, "2")
  expect_true(nzchar(value$hoy))
  expect_error(QuipuDocs::row_values(data, 0L))
})

test_that("Manual and column field mappings use the version two JSON contract", {
  mapping <- list(name = list(origin = "manual", value = "Ana"),
                  role = list(origin = "column", value = "Role"))
  path <- tempfile(fileext = ".json")
  QuipuDocs::save_mapping_config(mapping, file = path)
  contents <- QuipuDocs::read_mapping_config(path)
  expect_identical(contents$mapping$name$origin, "manual")
  expect_identical(contents$mapping$role$value, "Role")
})

test_that("Pasted tabular text preserves leading zeros", {
  data <- QuipuDocs::parse_table_text("ID\tName\n0010\tAna")
  expect_identical(data$ID[[1L]], "0010")
})
