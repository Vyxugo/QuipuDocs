# Fill a Word document template

Replaces text fields and inserts generated QR codes and supported images
in DOCX document parts. Preserves original Word shape geometry and uses
per-part OOXML image relationships. Embedded Excel cell images are
resolved through `quipu_image_refs` metadata supplied by earlier Quipu
modules.

## Usage

``` r
fill_docx_template(
  template,
  values,
  output,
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
  allow_local_images = TRUE,
  preserve_unassigned = character()
)
```

## Arguments

- template:

  Existing Word `.docx` template.

- values:

  Named list of field values for one document.

- output:

  Destination `.docx` path.

- qr_size_cm:

  Default inline QR side length in centimeters.

- qr_background:

  QR background, `"white"` or `"transparent"`.

- qr_color:

  Hexadecimal foreground color for QR modules.

- qr_border:

  QR shape outline behavior: `"match"`, `"template"`, `"none"`.

- render_as:

  Optional named list/vector of field rendering types.

- image_fit:

  Default image fitting mode: `"fit"` or `"fill"`.

- image_width_cm:

  Default width of inline images in centimeters.

- image_height_cm:

  Optional maximum inline height in centimeters.

- image_options:

  Optional named per-field Word image options.

- image_cache_dir:

  Optional validated Quipu image cache directory.

- allow_local_images:

  Whether direct local image paths are accepted.

- preserve_unassigned:

  Character vector of fields left as placeholders.

## Value

Invisibly returns the output DOCX path.
