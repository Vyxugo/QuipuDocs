# Quipu regression tests use the definitive API and contracts.

test_that("Private image caches validate ownership before deletion", {
  cache <- QuipuDocs::create_image_cache()
  expect_true(dir.exists(cache))
  expect_error(QuipuDocs::clear_image_cache(tempdir()))
  expect_no_error(QuipuDocs::clear_image_cache(cache))
})

test_that("Image URL classification does not download and rejects unsafe schemes", {
  classify <- .quipu_internal(".classify_image_url")
  expect_identical(classify("https://example.org/image.png"), "image_url")
  expect_identical(classify("https://example.org/page"), "web_url")
  expect_identical(classify("file:///etc/passwd"), "text")
})

test_that("IP classification blocks localhost and reserved ranges", {
  public <- .quipu_internal(".is_public_ipv4")
  expect_false(public("127.0.0.1"))
  expect_false(public("192.168.1.1"))
  expect_false(public("169.254.1.1"))
  expect_false(public("256.1.2.3"))
})
