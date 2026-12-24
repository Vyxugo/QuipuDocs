# QuipuDocs 0.3.1

- Format scientific manuscripts for a journal. The new "Manuscript" tab, and
  `read_manuscript()`, `read_journal_template()` and `format_manuscript()`,
  recognize the parts of a 'Word' manuscript and apply the styles, page setup,
  headers and footers of the journal's own template. Text, tables, figures and
  equations are compared before and after formatting. Statements can be moved
  before the references, and tables and figures to the end. Figures and
  tables without a number can be numbered, together with the mentions linked to
  them. Contact
  tables are left out, and working notes and links to private files are reported.
  Three general
  templates and an example manuscript are included.
- Without a PDF converter, letters and manuscripts are now shown page by page
  with their headers and logos; letters can be saved as PDF from the browser.
- Downloads work in the version that runs inside the browser.
- `generate_batch()` gains `folder_pattern` to place each document in a
  subfolder named from a field. The app also lets you choose the name and
  folder of the exported files.
- Certificates no longer break large texts into two lines when they fit in one.
- PDF files made from 'Word' keep the lines drawn with the theme color, such as
  those of a footer or a signature, and no longer leave half-empty pages before
  long paragraphs.
- Fields that match a column are filled from the first preview, without opening
  the Fields panel.
- An object moved again before the previous move was saved, such as a QR code,
  no longer returns to its earlier position. The preview waits for the last
  change, and a QR code without data is shown with its real size.
- Certificates are checked and exported faster, with the same pixels at the
  chosen resolution.
- In manuscripts, headings stay with their text, figures with their captions
  and table titles with their tables. Long tables repeat the header row on each
  page, and displayed equations are centered unless the journal's template shows
  another format.
- 'Word' files that would expand to an unreasonable size are rejected.
- The certificate toolbar is no longer covered after loading the example, and
  the main menu and all buttons follow the language chosen in the app.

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
