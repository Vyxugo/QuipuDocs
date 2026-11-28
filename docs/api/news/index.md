# Changelog

## QuipuDocs 0.3.0

Initial CRAN release.

### Features

- Read input data from Excel, CSV, TSV or Google Sheets with
  [`read_data()`](https://vyxugo.github.io/QuipuDocs/api/reference/read_data.md),
  or from pasted tables with
  [`parse_table_text()`](https://vyxugo.github.io/QuipuDocs/api/reference/parse_table_text.md),
  and check it against template fields with
  [`validate_data()`](https://vyxugo.github.io/QuipuDocs/api/reference/validate_data.md).
- Match template fields to table columns with
  [`auto_map_fields()`](https://vyxugo.github.io/QuipuDocs/api/reference/auto_map_fields.md)
  and
  [`apply_field_mapping()`](https://vyxugo.github.io/QuipuDocs/api/reference/apply_field_mapping.md);
  save and reload mappings as JSON with
  [`save_mapping_config()`](https://vyxugo.github.io/QuipuDocs/api/reference/save_mapping_config.md)
  and
  [`read_mapping_config()`](https://vyxugo.github.io/QuipuDocs/api/reference/read_mapping_config.md).
- Fill ‘Word’ templates that use `{{field}}` placeholders with
  [`fill_docx_template()`](https://vyxugo.github.io/QuipuDocs/api/reference/fill_docx_template.md),
  and convert the results to PDF or PNG with
  [`convert_docx_to_pdf()`](https://vyxugo.github.io/QuipuDocs/api/reference/convert_docx_to_pdf.md)
  and
  [`convert_docx_to_png()`](https://vyxugo.github.io/QuipuDocs/api/reference/convert_docx_to_png.md).
- Design certificates on a background image with text, image and QR
  elements using
  [`new_certificate_element()`](https://vyxugo.github.io/QuipuDocs/api/reference/new_certificate_element.md)
  and
  [`render_certificate()`](https://vyxugo.github.io/QuipuDocs/api/reference/render_certificate.md),
  and export them as images or PDF.
- Generate one file per row with
  [`generate_batch()`](https://vyxugo.github.io/QuipuDocs/api/reference/generate_batch.md),
  or a single document with
  [`generate_document()`](https://vyxugo.github.io/QuipuDocs/api/reference/generate_document.md).
  Output is written to a temporary directory unless `output_dir` is
  supplied.
- Turn fields named `{{qr_...}}` into QR codes with
  [`generate_qr()`](https://vyxugo.github.io/QuipuDocs/api/reference/generate_qr.md).
- Launch a local ‘Shiny’ application with
  [`quipu()`](https://vyxugo.github.io/QuipuDocs/api/reference/quipu.md)
  to preview and export documents, with an English/Spanish interface.
- Bundled example data and templates are available through
  [`quipu_examples()`](https://vyxugo.github.io/QuipuDocs/api/reference/quipu_examples.md).
