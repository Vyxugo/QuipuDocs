# Build a bilingual schematic HTML preview of a Word document

Highlights substituted fields and image/QR placeholders without exposing
remote image URLs. It is not a layout-accurate Word rendering.

## Usage

``` r
render_docx_html_preview(
  template,
  values,
  render_as = NULL,
  image_options = NULL,
  preserve_unassigned = character(),
  language = "en"
)
```

## Arguments

- template:

  Existing DOCX template file.

- values:

  Named list of document field values.

- render_as:

  Optional named field render types.

- image_options:

  Optional named per-field image options.

- preserve_unassigned:

  Fields left as unmodified placeholders.

- language:

  UI label language: `"en"` or `"es"`.

## Value

HTML character string.
