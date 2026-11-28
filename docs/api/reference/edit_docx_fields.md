# Edit placeholders in a Word template

Creates an edited copy of a DOCX template. Field names are normalized.
The `add` list uses `search` and `field`, for example
`list(search = "Place:", field = "city")`.

## Usage

``` r
edit_docx_fields(template, output, rename = NULL, remove = NULL, add = NULL)
```

## Arguments

- template:

  Path to an existing `.docx` template.

- output:

  Destination `.docx` path.

- rename:

  Named character vector of old field names and replacement names.

- remove:

  Character vector of field names to remove.

- add:

  Optional list containing `search` and `field`.

## Value

A list with `output` and `changes`.
