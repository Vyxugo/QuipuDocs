# Render a Word document preview as PNG

Fills a temporary DOCX using Quipu and converts its first page to PNG.
PDF pagination may differ from Microsoft Word. The caller is responsible
for cleaning up the returned temporary file and its directory.

## Usage

``` r
create_docx_preview(
  template,
  values,
  qr_size_cm = 3,
  qr_background = "white",
  qr_color = "#000000",
  qr_border = "match",
  render_as = NULL,
  image_fit = "fit",
  image_width_cm = 5,
  image_height_cm = NULL,
  image_options = NULL,
  image_cache_dir = NULL,
  allow_local_images = TRUE
)
```

## Arguments

- template:

  Existing DOCX template.

- values:

  Named list of document field values.

- qr_size_cm:

  Default inline QR side length in centimeters.

- qr_background:

  QR background: `"white"` or `"transparent"`.

- qr_color:

  QR foreground color.

- qr_border:

  QR outline handling mode.

- render_as:

  Optional named field render types.

- image_fit:

  Default `"fit"` or `"fill"`.

- image_width_cm:

  Default inline width in centimeters.

- image_height_cm:

  Optional maximum inline image height.

- image_options:

  Optional per-field image options.

- image_cache_dir:

  Optional Quipu private image cache.

- allow_local_images:

  Allow local image files in direct R calls.

## Value

Path to the generated temporary PNG.
