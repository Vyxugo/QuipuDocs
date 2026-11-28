# Read images embedded inside Excel cells

Follows a cell's `vm` metadata through Excel rich values and OOXML
relationships. Media file ordering is never used to infer cell
positions. Floating pictures and `IMAGE()` links without local media are
not extracted.

## Usage

``` r
read_excel_cell_images(
  file,
  sheet = 1,
  extract = FALSE,
  cache_dir = NULL,
  language = "en"
)
```

## Arguments

- file:

  Path to an existing `.xlsx` or `.xlsm` workbook.

- sheet:

  A 1-based sheet index or exact sheet name.

- extract:

  Whether to extract and validate image bytes.

- cache_dir:

  An image cache returned by
  [`create_image_cache()`](https://vyxugo.github.io/QuipuDocs/api/reference/create_image_cache.md).
  Required when `extract` is `TRUE`; the caller owns cache cleanup.

- language:

  User-facing language, `"en"` or `"es"`. Error conditions retain
  language-independent keys for session-level translation.

## Value

A `data.frame` with one row per indexed image. Columns include `source`,
`sheet`, `cell`, `row`, `column`, `resource_id`, `media_part`, `mime`,
`local_path`, `width`, `height`, `status`, `error`, and `error_key`. The
`excel_range` and `excel_header_row` attributes describe the source
worksheet range used by
[`read_data()`](https://vyxugo.github.io/QuipuDocs/api/reference/read_data.md)
to align images with rows.
