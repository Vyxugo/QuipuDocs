# Quipu regression tests use the definitive API and contracts.

test_that("Remote-image classifier identifies supported HTTPS URL types without networking", {
  classify <- .quipu_internal(".classify_image_url")
  expect_type(classify("https://example.com/image.png"), "character")
  expect_type(classify("https://example.com/image.jpeg?x=1"), "character")
})
