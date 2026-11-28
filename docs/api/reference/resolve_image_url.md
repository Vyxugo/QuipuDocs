# Resolve a public HTTPS image into a validated local resource

Downloads only when called. Supports public PNG, JPEG and WebP URLs,
plus public Google Drive file links. Every redirect is checked
independently; DNS is validated and pinned to the HTTPS request. Local
hosts, private addresses, HTTP URLs and nonstandard ports are rejected.
The source URL is not returned or saved in metadata.

## Usage

``` r
resolve_image_url(
  url,
  cache_dir = NULL,
  max_bytes = 10485760,
  timeout = 15,
  max_redirects = 3L,
  language = "en"
)
```

## Arguments

- url:

  A single URL or an empty value.

- cache_dir:

  Directory from
  [`create_image_cache()`](https://vyxugo.github.io/QuipuDocs/api/reference/create_image_cache.md).
  If `NULL`, a new private image cache is created and returned in
  `cache_dir`.

- max_bytes:

  Maximum download size (default 10 MiB, hard cap 50 MiB).

- timeout:

  Per-request timeout in seconds, from 1 to 120.

- max_redirects:

  Maximum number of checked redirects, from 0 to 5.

- language:

  User-facing error language: `"en"` (default) or `"es"`.

## Value

A resource list containing `source`, `resource_id`, `mime`,
`local_path`, `width`, `height`, `status`, `error`, and `cache_dir`. On
failure, `error_key`, `error_parameters`, and `error_context` allow the
application to retranslate the error for another session language.
