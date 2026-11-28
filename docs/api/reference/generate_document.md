# Generate a single document from named field values

Generate a single document from named field values

## Usage

``` r
generate_document(
  template,
  values,
  output_dir = tempfile("quipu_document_"),
  ...
)
```

## Arguments

- template:

  An existing DOCX or certificate background file.

- values:

  Named list containing one scalar per field.

- output_dir:

  Output directory.

- ...:

  Additional named arguments for
  [`generate_batch()`](https://vyxugo.github.io/QuipuDocs/api/reference/generate_batch.md).

## Value

The same result structure as
[`generate_batch()`](https://vyxugo.github.io/QuipuDocs/api/reference/generate_batch.md).

## Examples

``` r
template <- file.path(quipu_examples(), "invitation_letter.docx")
fields <- get_template_fields(template)
values <- as.list(stats::setNames(fields, fields))
result <- generate_document(template, values, formats = "docx")
result$files
#> [1] "C:\\Users\\ceigras\\AppData\\Local\\Temp\\RtmpSCViBy\\quipu_document_2860e061749/Word/1_nombre.docx"
```
