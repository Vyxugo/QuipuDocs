# QuipuDocs 0.3.0

Initial CRAN release.

## Features

- Read input data from Excel, CSV, TSV or Google Sheets with `read_data()`,
  or from pasted tables with `parse_table_text()`, and check it against
  template fields with `validate_data()`.
- Match template fields to table columns with `auto_map_fields()` and
  `apply_field_mapping()`; save and reload mappings as JSON with
  `save_mapping_config()` and `read_mapping_config()`.
- Fill 'Word' templates that use `{{field}}` placeholders with
  `fill_docx_template()`, and convert the results to PDF or PNG with
  `convert_docx_to_pdf()` and `convert_docx_to_png()`.
- Design certificates on a background image with text, image and QR elements
  using `new_certificate_element()` and `render_certificate()`, and export them
  as images or PDF.
- Generate one file per row with `generate_batch()`, or a single document with
  `generate_document()`. Output is written to a temporary directory unless
  `output_dir` is supplied.
- Turn fields named `{{qr_...}}` into QR codes with `generate_qr()`.
- Launch a local 'Shiny' application with `quipu()` to preview and export
  documents, with an English/Spanish interface.
- Bundled example data and templates are available through `quipu_examples()`.
