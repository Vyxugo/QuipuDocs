# Generate Word documents or certificates from table rows

Each input row produces one set of requested output formats. Remote
image validation failures are reported per row without aborting the
whole batch. Uses the Quipu v3 certificate model and the renamed
DOCX/PDF APIs.

## Usage

``` r
generate_batch(
  data,
  template,
  output_dir = tempfile("quipu_output_"),
  formats = NULL,
  filename_pattern = NULL,
  elements = NULL,
  progress = NULL,
  compress = FALSE,
  qr_size_cm = 3,
  row_indices = NULL,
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
  pdf_engine = "auto",
  dpi = 300,
  language = "en"
)
```

## Arguments

- data:

  A non-empty data frame, including optional `quipu_image_refs`.

- template:

  An existing DOCX, PNG, or JPEG template path.

- output_dir:

  Output directory, created if necessary. Defaults to a new folder
  inside [`tempdir()`](https://rdrr.io/r/base/tempfile.html); pass a
  path to keep the generated files.

- formats:

  `"docx"`/`"pdf"` for Word or `"png"`/`"jpg"`/`"pdf"` for images.

- filename_pattern:

  Template for output names such as `"{{n}}_{{name}}"`.

- elements:

  Certificate elements using the Quipu v3 design structure.

- progress:

  Optional callback `function(current, total)`.

- compress:

  Create a ZIP containing successful outputs.

- qr_size_cm:

  QR side length for Word, in centimeters.

- row_indices:

  Original one-based data row numbers to use for `{{n}}`.

- qr_background:

  QR background: `"white"` or `"transparent"`.

- qr_color:

  QR module color.

- qr_border:

  QR border strategy: `"match"`, `"template"`, or `"none"`.

- render_as:

  Optional named field render types for DOCX templates.

- image_fit:

  Default Word image fitting strategy.

- image_width_cm:

  Default Word inline image width.

- image_height_cm:

  Optional maximum Word inline image height.

- image_options:

  Per-field Word image options.

- image_cache_dir:

  Optional Quipu private image cache.

- allow_local_images:

  Permit local image paths; servers should pass `FALSE`.

- pdf_engine:

  Either `"auto"` or `"dxpdf"`.

- dpi:

  Image certificate output DPI (72–1200).

- language:

  User-visible message/date language, `"en"` or `"es"`.

## Value

A list with `files`, `errors` (including localization keys), `warnings`,
`warning_keys`, `directory`, and `zip`.

## Examples

``` r
template <- file.path(quipu_examples(), "invitation_letter.docx")
fields <- get_template_fields(template)
data <- as.data.frame(as.list(stats::setNames(fields, fields)))
result <- generate_batch(data, template,
                         output_dir = tempfile("quipu_output_"),
                         formats = "docx")
result$files
#> [1] "C:\\Users\\ceigras\\AppData\\Local\\Temp\\RtmpSCViBy\\quipu_output_2860585e57e9/Word/1_nombre.docx"
```
