# Detect the supported DOCX-to-PDF engine

Quipu uses dxpdf through Python for PDF conversion.

## Usage

``` r
detect_pdf_engine(engine = "auto")
```

## Arguments

- engine:

  `"auto"` or `"dxpdf"`.

## Value

`"dxpdf"` if available, otherwise an empty string.
