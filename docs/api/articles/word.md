# Word templates and field mapping

Use Word `.docx` files as templates for structured data.

## Placeholders

Create a Word file with fields such as `{{name}}`, `{{course}}` and
`{{date}}`. Map these placeholders to columns or manual values in the
app.

## Example template

The installed sample is `inst/templates/invitation_letter.docx`.

``` r

example_dir <- quipu_examples()
file.path(example_dir, "invitation_letter.docx")
```

## Generate outputs

The application can generate individual or batch DOCX documents. PDF
output uses dxpdf. If the PDF engine is not detected, select **Set up
Python + dxpdf** in Word settings to prepare an isolated Python
environment (requires internet the first time). Preview Word documents
before exporting.

## Notes

Image and QR placeholders require compatible values and sufficient
permissions for any remote resources. The new API uses functions such as
[`get_template_fields()`](https://vyxugo.github.io/QuipuDocs/api/reference/get_template_fields.md),
[`fill_docx_template()`](https://vyxugo.github.io/QuipuDocs/api/reference/fill_docx_template.md)
and
[`generate_batch()`](https://vyxugo.github.io/QuipuDocs/api/reference/generate_batch.md).
