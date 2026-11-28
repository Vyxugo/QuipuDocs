# Render a certificate as an image

Renders the current Quipu certificate schema. Text alignment does not
affect the object position. Missing image or QR values are skipped
unless `preview` is set, in which case localized placeholders are
displayed.

## Usage

``` r
render_certificate(
  background,
  elements,
  values = list(),
  output_width = NULL,
  image_cache_dir = NULL,
  allow_local_images = TRUE,
  preview = FALSE,
  language = "en",
  qr_cache = NULL,
  render_cache = NULL
)
```

## Arguments

- background:

  Path to the background image.

- elements:

  Certificate design elements.

- values:

  Named values for the selected data row.

- output_width:

  Optional output width in pixels.

- image_cache_dir:

  Optional private image-cache path.

- allow_local_images:

  Whether local image paths can be used.

- preview:

  Show placeholders for missing sources when TRUE.

- language:

  User-facing message language (`en` or `es`).

- qr_cache:

  Optional QR image cache shared within one batch.

- render_cache:

  Optional bounded graphics cache for a certificate batch.

## Value

A `magick-image` certificate.
