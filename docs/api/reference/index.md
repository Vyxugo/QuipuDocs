# Package index

## Launch and examples

- [`quipu()`](https://vyxugo.github.io/QuipuDocs/api/reference/quipu.md)
  : Launch the Quipu application
- [`quipu_examples()`](https://vyxugo.github.io/QuipuDocs/api/reference/quipu_examples.md)
  : Access the example files included with Quipu

## Data and mapping

- [`read_data()`](https://vyxugo.github.io/QuipuDocs/api/reference/read_data.md)
  : Read data from Excel, CSV, TSV or Google Sheets
- [`validate_data()`](https://vyxugo.github.io/QuipuDocs/api/reference/validate_data.md)
  : Validate table columns against template fields
- [`row_values()`](https://vyxugo.github.io/QuipuDocs/api/reference/row_values.md)
  : Get document values from one table row
- [`parse_table_text()`](https://vyxugo.github.io/QuipuDocs/api/reference/parse_table_text.md)
  : Parse a pasted tab-separated table
- [`create_excel_template()`](https://vyxugo.github.io/QuipuDocs/api/reference/create_excel_template.md)
  : Create an empty Excel input template
- [`auto_map_fields()`](https://vyxugo.github.io/QuipuDocs/api/reference/auto_map_fields.md)
  : Automatically match template fields with table columns
- [`apply_field_mapping()`](https://vyxugo.github.io/QuipuDocs/api/reference/apply_field_mapping.md)
  : Apply a field mapping to a data table
- [`save_mapping_config()`](https://vyxugo.github.io/QuipuDocs/api/reference/save_mapping_config.md)
  : Save field mappings and certificate elements to JSON
- [`read_mapping_config()`](https://vyxugo.github.io/QuipuDocs/api/reference/read_mapping_config.md)
  : Read a Quipu mapping configuration from JSON

## Word and document conversion

- [`get_template_fields()`](https://vyxugo.github.io/QuipuDocs/api/reference/get_template_fields.md)
  : List the fields in a Word template
- [`edit_docx_fields()`](https://vyxugo.github.io/QuipuDocs/api/reference/edit_docx_fields.md)
  : Edit placeholders in a Word template
- [`fill_docx_template()`](https://vyxugo.github.io/QuipuDocs/api/reference/fill_docx_template.md)
  : Fill a Word document template
- [`extract_docx_paragraphs()`](https://vyxugo.github.io/QuipuDocs/api/reference/extract_docx_paragraphs.md)
  : Extract text from Word paragraphs
- [`render_docx_html_preview()`](https://vyxugo.github.io/QuipuDocs/api/reference/render_docx_html_preview.md)
  : Build a bilingual schematic HTML preview of a Word document
- [`create_docx_preview()`](https://vyxugo.github.io/QuipuDocs/api/reference/create_docx_preview.md)
  : Render a Word document preview as PNG
- [`convert_docx_to_pdf()`](https://vyxugo.github.io/QuipuDocs/api/reference/convert_docx_to_pdf.md)
  : Convert Word documents to PDF
- [`convert_docx_to_png()`](https://vyxugo.github.io/QuipuDocs/api/reference/convert_docx_to_png.md)
  : Rasterize the first page of a Word document as PNG
- [`detect_pdf_engine()`](https://vyxugo.github.io/QuipuDocs/api/reference/detect_pdf_engine.md)
  : Detect the supported DOCX-to-PDF engine
- [`setup_dxpdf()`](https://vyxugo.github.io/QuipuDocs/api/reference/setup_dxpdf.md)
  : Prepare Python and dxpdf for Word-to-PDF conversion

## Certificates and batches

- [`new_certificate_element()`](https://vyxugo.github.io/QuipuDocs/api/reference/new_certificate_element.md)
  : Create a certificate element
- [`save_design()`](https://vyxugo.github.io/QuipuDocs/api/reference/save_design.md)
  : Save a certificate design
- [`read_design()`](https://vyxugo.github.io/QuipuDocs/api/reference/read_design.md)
  : Read a certificate design
- [`render_certificate()`](https://vyxugo.github.io/QuipuDocs/api/reference/render_certificate.md)
  : Render a certificate as an image
- [`convert_image_to_pdf()`](https://vyxugo.github.io/QuipuDocs/api/reference/convert_image_to_pdf.md)
  : Save a certificate image as a one-page PDF
- [`generate_batch()`](https://vyxugo.github.io/QuipuDocs/api/reference/generate_batch.md)
  : Generate Word documents or certificates from table rows
- [`generate_document()`](https://vyxugo.github.io/QuipuDocs/api/reference/generate_document.md)
  : Generate a single document from named field values

## Images and QR

- [`generate_qr()`](https://vyxugo.github.io/QuipuDocs/api/reference/generate_qr.md)
  : Generate a QR code as an image or PNG file
- [`is_qr_field()`](https://vyxugo.github.io/QuipuDocs/api/reference/is_qr_field.md)
  : Identify QR template fields
- [`read_excel_cell_images()`](https://vyxugo.github.io/QuipuDocs/api/reference/read_excel_cell_images.md)
  : Read images embedded inside Excel cells
- [`read_sheets_cell_images()`](https://vyxugo.github.io/QuipuDocs/api/reference/read_sheets_cell_images.md)
  : Read native Google Sheets cell images and IMAGE formulas
  (experimental)
- [`resolve_image_url()`](https://vyxugo.github.io/QuipuDocs/api/reference/resolve_image_url.md)
  : Resolve a public HTTPS image into a validated local resource
- [`create_image_cache()`](https://vyxugo.github.io/QuipuDocs/api/reference/create_image_cache.md)
  : Create a private image cache
- [`clear_image_cache()`](https://vyxugo.github.io/QuipuDocs/api/reference/clear_image_cache.md)
  : Remove a private image cache

## Text utilities

- [`normalize_field_name()`](https://vyxugo.github.io/QuipuDocs/api/reference/normalize_field_name.md)
  : Normalize a template field name
- [`extract_text_fields()`](https://vyxugo.github.io/QuipuDocs/api/reference/extract_text_fields.md)
  : Extract fields from a text template
- [`fill_text_template()`](https://vyxugo.github.io/QuipuDocs/api/reference/fill_text_template.md)
  : Replace fields in a text template
- [`format_date()`](https://vyxugo.github.io/QuipuDocs/api/reference/format_date.md)
  : Format dates in English or Spanish

## Translations and conditions

- [`translate_quipu()`](https://vyxugo.github.io/QuipuDocs/api/reference/translate_quipu.md)
  : Translate a Quipu message
- [`abort_quipu()`](https://vyxugo.github.io/QuipuDocs/api/reference/abort_quipu.md)
  : Raise a localizable Quipu error
- [`warn_quipu()`](https://vyxugo.github.io/QuipuDocs/api/reference/warn_quipu.md)
  : Raise a localizable Quipu warning
- [`inform_quipu()`](https://vyxugo.github.io/QuipuDocs/api/reference/inform_quipu.md)
  : Signal a localizable Quipu message
- [`format_quipu_condition()`](https://vyxugo.github.io/QuipuDocs/api/reference/format_quipu_condition.md)
  : Format a Quipu condition for the user's selected language
