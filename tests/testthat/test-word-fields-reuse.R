# Compare the actual extracted OOXML package, not ZIP timestamps or metadata.
.word_unpacked_members <- function(document) {
  directory <- tempfile("quipu_word_members_")
  dir.create(directory)
  on.exit(unlink(directory, recursive = TRUE, force = TRUE), add = TRUE)
  members <- utils::unzip(document, list = TRUE)$Name
  files <- members[!endsWith(members, "/")]
  utils::unzip(document, exdir = directory)
  result <- lapply(files, function(file) {
    path <- file.path(directory, file)
    if (grepl("[.]png$", file, ignore.case = TRUE)) {
      return(magick::image_data(magick::image_read(path), channels = "rgba"))
    }
    readBin(path, what = "raw", n = file.info(path)$size)
  })
  stats::setNames(result, files)
}

test_that("batch Word DOCX output matches independent fills for text and QR", {
  template <- test_path("fixtures", "word_qr_shape.docx")
  data <- data.frame(
    nombre = c("Ana García", "Luis Pérez"),
    qr_enlace = c("https://example.org/a", "https://example.org/b"),
    stringsAsFactors = FALSE
  )
  batch_dir <- tempfile("quipu_word_batch_equivalence_")
  on.exit(unlink(batch_dir, recursive = TRUE, force = TRUE), add = TRUE)
  batch <- QuipuDocs::generate_batch(
    data, template, output_dir = batch_dir, formats = "docx",
    filename_pattern = "{{n}}_document", compress = FALSE,
    render_as = c(qr_enlace = "qr"),
    qr_background = "transparent", qr_border = "template"
  )
  expect_equal(nrow(batch$errors), 0L)
  expect_length(batch$files, 2L)
  expect_true(all(file.exists(batch$files)))

  get_row_values <- .quipu_internal("get_row_values")
  singles <- vapply(seq_len(nrow(data)), function(i) tempfile(fileext = ".docx"),
                    character(1))
  on.exit(unlink(singles), add = TRUE)
  for (index in seq_len(nrow(data))) {
    single <- singles[[index]]
    QuipuDocs::fill_docx_template(
      template, get_row_values(data, index, index, "en"), single,
      render_as = c(qr_enlace = "qr"),
      qr_background = "transparent", qr_border = "template"
    )
    expect_identical(.word_unpacked_members(batch$files[[index]]),
                     .word_unpacked_members(single))
  }
})

test_that("batch Word DOCX output matches independent fills for headers and missing fields", {
  template <- .quipu_example("invitation_letter.docx")
  data <- data.frame(
    nombre = c("Elena", "María"),
    cargo = c("Coordinator", "Director"),
    stringsAsFactors = FALSE
  )
  batch_dir <- tempfile("quipu_word_batch_headers_")
  on.exit(unlink(batch_dir, recursive = TRUE, force = TRUE), add = TRUE)
  batch <- QuipuDocs::generate_batch(
    data, template, output_dir = batch_dir, formats = "docx",
    filename_pattern = "{{n}}_document", compress = FALSE
  )
  expect_equal(nrow(batch$errors), 0L)
  expect_length(batch$files, 2L)

  get_row_values <- .quipu_internal("get_row_values")
  singles <- vapply(seq_len(nrow(data)), function(i) tempfile(fileext = ".docx"),
                    character(1))
  on.exit(unlink(singles), add = TRUE)
  for (index in seq_len(nrow(data))) {
    single <- singles[[index]]
    QuipuDocs::fill_docx_template(
      template, get_row_values(data, index, index, "en"), single
    )
    expect_identical(.word_unpacked_members(batch$files[[index]]),
                     .word_unpacked_members(single))
  }
})

test_that("batch Word DOCX output preserves shape images and media", {
  template <- test_path("fixtures", "word_images.docx")
  data <- data.frame(
    nombre = "Rosa",
    foto = .quipu_example("certificate_background.png"),
    stringsAsFactors = FALSE
  )
  batch_dir <- tempfile("quipu_word_batch_images_")
  on.exit(unlink(batch_dir, recursive = TRUE, force = TRUE), add = TRUE)
  batch <- QuipuDocs::generate_batch(
    data, template, output_dir = batch_dir, formats = "docx",
    filename_pattern = "{{n}}_document", compress = FALSE,
    render_as = c(foto = "image"), allow_local_images = TRUE
  )
  expect_equal(nrow(batch$errors), 0L)
  expect_length(batch$files, 1L)

  single <- tempfile(fileext = ".docx")
  on.exit(unlink(single), add = TRUE)
  QuipuDocs::fill_docx_template(
    template, .quipu_internal("get_row_values")(data, 1L, 1L, "en"), single,
    render_as = c(foto = "image"), allow_local_images = TRUE
  )
  expect_identical(.word_unpacked_members(batch$files[[1L]]),
                   .word_unpacked_members(single))
})

test_that("Word placeholder discovery is unchanged after one extraction", {
  template <- test_path("fixtures", "word_qr_shape.docx")
  directory <- tempfile("quipu_word_once_")
  dir.create(directory)
  on.exit(unlink(directory, recursive = TRUE, force = TRUE), add = TRUE)
  .quipu_internal(".unpack_docx")(template, directory)
  expect_identical(
    .quipu_internal(".docx_fields_from_directory")(directory),
    QuipuDocs::get_template_fields(template)
  )
})
