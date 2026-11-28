# Parse a pasted tab-separated table

Assumes the first nonempty line contains headers and keeps values as
text. Blank data rows are removed; column names must be unambiguous.

## Usage

``` r
parse_table_text(text)
```

## Arguments

- text:

  Text copied from Excel or Google Sheets, with tab separators.

## Value

A `data.frame` with text columns.

## Examples

``` r
parse_table_text("name\trole\nAna\tManager")
#>   name    role
#> 1  Ana Manager
```
