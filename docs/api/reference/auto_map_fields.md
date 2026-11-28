# Automatically match template fields with table columns

Matches field and column names after normalization. For a `qr_*` field,
a matching link column is used when the field has no dedicated column.
Otherwise, the special value `"__manual__"` is returned. The match is
based on actual source column labels, which are never translated.

## Usage

``` r
auto_map_fields(fields, columns = NULL)
```

## Arguments

- fields:

  Character vector of template field names.

- columns:

  Optional character vector of source column names.

## Value

Named character vector of source columns or `"__manual__"`.

## Examples

``` r
auto_map_fields(c("name", "qr_link"), c("Name", "link"))
#>    name qr_link 
#>  "Name"  "link" 
```
