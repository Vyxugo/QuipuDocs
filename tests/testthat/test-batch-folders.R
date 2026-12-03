test_that("Word batches can be split into one subfolder per column value", {
  template <- file.path(QuipuDocs::quipu_examples(), "invitation_letter.docx")
  fields <- QuipuDocs::get_template_fields(template)
  data <- as.data.frame(as.list(stats::setNames(fields, fields)),
                        stringsAsFactors = FALSE)[rep(1L, 4L), , drop = FALSE]
  data$nombre <- c("Ana Ruiz", "Luis Paz", "Ana Ruiz", "Eva Sol")
  data$course <- c("Excel Avanzado", "R: básico", "R: básico", "")
  output_dir <- tempfile("quipu_folders_word_")
  on.exit(unlink(c(output_dir, paste0(output_dir, ".zip")),
                 recursive = TRUE, force = TRUE), add = TRUE)

  result <- QuipuDocs::generate_batch(
    data, template, output_dir = output_dir, formats = "docx",
    filename_pattern = "{{nombre}}", folder_pattern = "{{course}}",
    compress = TRUE, language = "es")

  expect_equal(nrow(result$errors), 0L)
  relative <- sort(substring(
    normalizePath(result$files, winslash = "/"),
    nchar(normalizePath(output_dir, winslash = "/")) + 2L))
  # Equal names in different folders keep their name; empty values share one folder.
  expect_identical(relative, sort(c(
    "Word/Excel_Avanzado/Ana_Ruiz.docx",
    "Word/R_básico/Luis_Paz.docx",
    "Word/R_básico/Ana_Ruiz.docx",
    "Word/Sin_valor/Eva_Sol.docx")))
  zipped <- utils::unzip(result$zip, list = TRUE)$Name
  expect_true("Word/Excel_Avanzado/Ana_Ruiz.docx" %in% zipped)
})

test_that("Certificate batches use the same folder pattern for every format", {
  background <- tempfile(fileext = ".png")
  magick::image_write(magick::image_blank(300, 200, "white"), background)
  elements <- list(QuipuDocs::new_certificate_element("{{nombre}}", x = 50, y = 50))
  data <- data.frame(nombre = c("Ana", "Ana"), course = c("A", "B"),
                     stringsAsFactors = FALSE)
  output_dir <- tempfile("quipu_folders_cert_")
  on.exit(unlink(output_dir, recursive = TRUE, force = TRUE), add = TRUE)

  result <- QuipuDocs::generate_batch(
    data, background, output_dir = output_dir, formats = c("png", "pdf"),
    elements = elements, dpi = 72L, filename_pattern = "{{nombre}}",
    folder_pattern = "{{course}}")

  expect_equal(nrow(result$errors), 0L)
  expect_true(all(file.exists(file.path(output_dir, c(
    "PNG/A/Ana.png", "PNG/B/Ana.png", "PDF/A/Ana.pdf", "PDF/B/Ana.pdf")))))
})

test_that("An empty or missing folder pattern keeps the flat layout", {
  template <- file.path(QuipuDocs::quipu_examples(), "invitation_letter.docx")
  fields <- QuipuDocs::get_template_fields(template)
  data <- as.data.frame(as.list(stats::setNames(fields, fields)),
                        stringsAsFactors = FALSE)[rep(1L, 2L), , drop = FALSE]
  for (pattern in list(NULL, "")) {
    output_dir <- tempfile("quipu_folders_flat_")
    result <- QuipuDocs::generate_batch(
      data, template, output_dir = output_dir, formats = "docx",
      filename_pattern = "{{n}}_doc", folder_pattern = pattern)
    expect_identical(sort(basename(dirname(result$files))), c("Word", "Word"))
    expect_identical(sort(basename(result$files)), c("1_doc.docx", "2_doc.docx"))
    unlink(output_dir, recursive = TRUE, force = TRUE)
  }
  expect_error(QuipuDocs::generate_batch(
    data, template, output_dir = tempfile(), formats = "docx",
    folder_pattern = c("a", "b")))
})
