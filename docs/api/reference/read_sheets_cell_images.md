# Read native Google Sheets cell images and IMAGE formulas (experimental)

Uses a per-user Apps Script API executable. The caller supplies an OAuth
token provider; Quipu never persists credentials or temporary content
URLs. The spreadsheet index contains cell references but no image bytes.
Set `extract = TRUE` to download and validate image data on demand.

## Usage

``` r
read_sheets_cell_images(
  url,
  sheet = 1L,
  deployment_id,
  token_provider,
  extract = FALSE,
  cache_dir = NULL,
  max_cells = 600000L,
  max_bytes = 4000000L,
  language = "en"
)
```

## Arguments

- url:

  A Google Sheets URL or spreadsheet ID.

- sheet:

  A sheet name or a one-based sheet index.

- deployment_id:

  An Apps Script API executable deployment ID.

- token_provider:

  Function returning a fresh OAuth token for the caller.

- extract:

  Whether to download image bytes after indexing; default `FALSE`.

- cache_dir:

  A private cache from
  [`create_image_cache()`](https://vyxugo.github.io/QuipuDocs/api/reference/create_image_cache.md),
  required when `extract = TRUE`.

- max_cells:

  Maximum scanned cells, from 1 to 1,000,000.

- max_bytes:

  Maximum bytes per image, from 1,024 to 4,000,000.

- language:

  Either `"en"` (default) or `"es"`, used for per-row errors.

## Value

A data frame describing detected images, including `error_key` for
retranslation and row-alignment attributes (`sheets_last_row`,
`sheets_last_column`, and `sheets_name`).

## Details

This API is experimental and is not yet integrated with the public Shiny
workflow. For routine Google Sheets imports, direct HTTPS image URLs in
cells remain the supported path.
