# Convert Word documents to PDF

Uses the local dxpdf engine. Inputs with identical destination base
names are rejected to avoid overwriting generated documents.

## Usage

``` r
convert_docx_to_pdf(files, output_dir = NULL, engine = "auto")
```

## Arguments

- files:

  Vector of existing DOCX file paths.

- output_dir:

  Destination folder, by default beside the first document.

- engine:

  `"auto"` or `"dxpdf"`.

## Value

Character vector of successful PDF output paths.
