# Quipu regression tests use the definitive API and contracts.

test_that("Image URL resolution rejects non-public and non-HTTPS resources", {
  for (url in c("file:///etc/passwd", "http://127.0.0.1/example.png")) {
    result <- QuipuDocs::resolve_image_url(url)
    expect_identical(result$status, "error")
    expect_true(is.character(result$error_key) && nzchar(result$error_key))
    expect_null(result$local_path)
    if (!is.null(result$cache_dir) && dir.exists(result$cache_dir)) {
      QuipuDocs::clear_image_cache(result$cache_dir)
    }
  }
})
