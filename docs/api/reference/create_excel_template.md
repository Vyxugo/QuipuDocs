# Create an empty Excel input template

Creates an `.xlsx` file with a column for each requested template field.
The automatic fields `hoy` and `n` are excluded.

## Usage

``` r
create_excel_template(fields, file, rows = 3L)
```

## Arguments

- fields:

  Column names to include.

- file:

  Output path ending in `.xlsx`.

- rows:

  Number of empty rows (1 to 10000).

## Value

The output path, invisibly.

## Examples

``` r
create_excel_template(c("name", "role"), tempfile(fileext = ".xlsx"))
```
