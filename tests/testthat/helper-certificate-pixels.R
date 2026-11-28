# Compare the visible certificate, not undefined RGB values beneath
# transparent pixels or ImageMagick-specific alpha representations.
# One 8-bit level of rounding is permitted; visible changes still fail.
.expect_same_certificate_pixels <- function(actual, expected) {
  visible_pixels <- function(image) {
    opaque <- magick::image_background(image, color = "white", flatten = TRUE)
    magick::image_data(opaque, channels = "rgb")
  }
  actual_pixels <- visible_pixels(actual)
  expected_pixels <- visible_pixels(expected)
  testthat::expect_identical(dim(actual_pixels), dim(expected_pixels))
  if (!identical(dim(actual_pixels), dim(expected_pixels))) {
    return(invisible(NULL))
  }
  maximum_difference <- max(abs(as.integer(actual_pixels) -
    as.integer(expected_pixels)))
  testthat::expect_lte(maximum_difference, 1L)
  invisible(NULL)
}
