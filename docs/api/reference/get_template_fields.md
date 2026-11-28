# List the fields in a Word template

Extracts and normalizes `{{field}}` placeholders from document text,
headers, footers, footnotes, and endnotes.

## Usage

``` r
get_template_fields(template)
```

## Arguments

- template:

  Path to an existing `.docx` file.

## Value

A character vector of normalized field names.

## Examples

``` r
template <- file.path(quipu_examples(), "invitation_letter.docx")
get_template_fields(template)
#> [1] "fecha"       "numero"      "nombre"      "cargo"       "institucion"
#> [6] "asunto"      "qr_enlace"   "expediente" 
```
