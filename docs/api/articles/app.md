# Using the Quipu Shiny app

Open the package application locally:

``` r

library(QuipuDocs)
quipu()
```

The interface provides a data workflow and document-generation areas for
Word templates and certificates.

## Language

Use the interface language selector to choose English or Spanish. This
changes user-visible labels and supported diagnostics without renaming
internal data columns or template markers.

## Data

Import a compatible Excel/CSV source, paste tabular data, or add manual
records. Google Sheets requires appropriate user authorization and OAuth
configuration.

## Word and certificates

A Word template can contain double-brace fields such as `{{name}}`. In
certificate mode, choose a background and place text, image or QR
objects on the canvas.

## Limitations

DOCX to PDF requires dxpdf. The editor’s interactive synchronization and
all integrations still require final RStudio tests after reconstruction.
