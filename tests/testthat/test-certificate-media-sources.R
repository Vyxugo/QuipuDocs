test_that("Images and QR codes keep independent source columns", {
  first <- QuipuDocs::new_certificate_element("{{imagen}}", type = "image",
    id = "image_one", source_column = "foto")
  second <- QuipuDocs::new_certificate_element("{{imagen}}", type = "image",
    id = "image_two", source_column = "logo")
  qr <- QuipuDocs::new_certificate_element("{{enlace}}", type = "qr",
    id = "qr_one", source_column = "expediente")
  elements <- list(first, second, qr)
  field_name <- .quipu_internal(".studio_media_field_name")
  render_element <- .quipu_internal(".studio_media_render_element")
  expect_false(identical(field_name(first$id), field_name(second$id)))
  expect_identical(render_element(first)$text,
    paste0("{{", field_name(first$id), "}}"))
  expect_identical(render_element(second)$text,
    paste0("{{", field_name(second$id), "}}"))
  expect_identical(render_element(qr)$text,
    paste0("{{", field_name(qr$id), "}}"))
  expect_identical(first$text, "{{imagen}}")
  expect_identical(render_element(first, list(foto = "photo.png"))$text,
    "{{foto}}")

  updated <- .quipu_internal(".update_design_element")(
    elements, first$id, list(source_column = "firma"), expected_revision = 0L)
  expect_identical(updated[[1L]]$source_column, "firma")
  expect_identical(updated[[2L]]$source_column, "logo")
  expect_identical(updated[[3L]]$source_column, "expediente")
  expect_identical(updated[[1L]]$revision, 1L)
  expect_identical(updated[[2L]]$revision, 0L)
})

test_that("Media sources survive duplicate and JSON round-trip", {
  original <- QuipuDocs::new_certificate_element("{{imagen}}", type = "image",
    id = "source_image", source_column = "fotografía principal")
  elements <- .quipu_internal(".duplicate_design_element")(
    list(original), original$id, new_id = "copy_image")
  expect_identical(elements[[2L]]$source_column, original$source_column)
  elements <- .quipu_internal(".update_design_element")(
    elements, "copy_image", list(source_column = "logo"))
  expect_identical(elements[[1L]]$source_column, "fotografía principal")
  expect_identical(elements[[2L]]$source_column, "logo")
  file <- tempfile(fileext = ".json")
  QuipuDocs::save_design(elements, file)
  restored <- QuipuDocs::read_design(file)
  expect_identical(restored[[1L]]$source_column, "fotografía principal")
  expect_identical(restored[[2L]]$source_column, "logo")
})

test_that("Older certificate designs still load", {
  original <- QuipuDocs::new_certificate_element("{{imagen}}", type = "image")
  old <- original
  old$source_column <- NULL
  parsed <- .quipu_internal(".parse_design_element")(old)
  expect_null(parsed$source_column)
  expect_error(QuipuDocs::new_certificate_element("Hi", type = "text",
    source_column = "logo"))
  expect_error(QuipuDocs::new_certificate_element("{{imagen}}", type = "image",
    source_column = ""))
})
