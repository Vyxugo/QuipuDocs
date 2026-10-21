# Phase 3 — URL image resources (Chasqui 0.3.0)

Scope: recognize URL image candidates, resolve HTTPS public images on demand,
validate remote MIME vs image signature and safe geometry, bound time/bytes,
validate redirects and DNS, and cache results in session-private temporary files.
This phase does **not** insert images into Word or certificates, nor extract
images embedded in Excel / Google Sheets. No URLs are downloaded during dataset
import or column-type inference.

## Public functions

- `crear_cache_imagenes()` creates a disposable private cache directory.
- `resolver_imagen_url(url, cache_dir = cache)` returns a normalized resource:
  `source`, `sheet`, `cell`, `row`, `column`, `resource_id`, `mime`, `local_path`,
  `width`, `height`, `status`, `error`, and `cache_dir`.
- `limpiar_cache_imagenes(cache)` removes only caches with Chasqui marker.

`status == "ok"` means a PNG/JPEG/WebP file was validated and stored in
`local_path`. `status == "error"` contains an English explanatory message;
`status == "missing"` means an empty URL. The original URL is not returned.
An image path is only valid for the lifetime of its cache.

## Example (manual, on demand)

```r
cache <- chasqui::crear_cache_imagenes()
recurso <- chasqui::resolver_imagen_url(
  "https://example.org/photo.png", cache_dir = cache
)
print(recurso[c("status", "mime", "width", "height", "error")])
chasqui::limpiar_cache_imagenes(cache)
```

The example address is illustrative and need not host a real image.

## Network rules

- HTTPS only, DNS hostname required, standard 443 port only; no embedded
  credentials, localhost, IP literals, or internal/reserved DNS addresses.
- Resolved IPv4 checked and pinned for the HTTPS transfer, no ambient proxy,
  no automatic libcurl redirects. Each redirect receives a new check.
- TLS certificate validation is required. Time, response size and redirect
  count are bounded. Response MIME and actual bytes must agree.
- PNG/JPEG/WebP only; maximum 40 million pixels per image.
- Google Drive `/file/d/.../view` is a webpage, not a direct image; authenticated
  Drive content and HTTP URLs are not supported at this stage.
- IPv6-only websites are deliberately not supported in this initial security
  profile. Some CDNs with special authentication may also be unsupported.
- Cache lifetime and cleanup belong to the caller/session. Never serialize the
  temporary path as permanent JSON configuration.

## Before integration

Run `devtools::test(filter = "phase3-url-images")`, `devtools::test()`,
`devtools::check()`. Test one permitted live public HTTPS image *manually*,
including a real JPEG and WebP, using one temporary cache. Verify no network
requests occur upon importing a large spreadsheet and that failures do not
expose query-string tokens. Then review `git diff` before any commit.
