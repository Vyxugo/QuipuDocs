# Save field mappings and certificate elements to JSON

Saves a version 2 Quipu configuration with English identifiers:
`mapping`, `elements`, `origin`, and `value`. Earlier configuration
formats are intentionally unsupported during the project rebuild.

## Usage

``` r
save_mapping_config(mapping, elements = list(), file)
```

## Arguments

- mapping:

  Named list of field mapping entries.

- elements:

  Optional list of certificate design elements.

- file:

  Destination JSON file path; the parent folder must exist.

## Value

`file`, invisibly.

## Examples

``` r
mapping <- list(name = list(origin = "manual", value = "Ana"))
path <- tempfile(fileext = ".json")
save_mapping_config(mapping, file = path)
```
