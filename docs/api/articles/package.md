# Introduction to Quipu

QuipuDocs is the R package behind the Quipu local Shiny application for
generating Word documents and certificates from tabular data. The
project is inspired by Andean khipu systems of recording information
with cords and knots; it is **not** a reproduction of those historic
systems.

## Launch the application

``` r

library(QuipuDocs)
quipu()
```

## Typical workflow

Import data, choose a template, map fields and preview the result before
batch generation. Available sources include compatible Excel/CSV files,
manually entered values and authorized Google Sheets.

## Examples

``` r

quipu_examples()
```

The sample files are installed in `inst/templates/`. The public API uses
English function names; the Shiny interface is designed to switch
between English and Spanish.

## Development status

Quipu is under active reconstruction. Tests and some integrations must
be validated in RStudio before production use.
