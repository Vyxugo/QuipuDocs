# Apply a field mapping to a data table

Each mapping entry uses `origin = "column"`, `"manual"`, or `"today"`.
The column source uses `value` for its original column name; manual
sources use `value` for their fixed text. The special template fields
`hoy` and `n` are populated later by
[`row_values()`](https://vyxugo.github.io/QuipuDocs/api/reference/row_values.md).

## Usage

``` r
apply_field_mapping(data, fields, mapping, language = "en")
```

## Arguments

- data:

  Optional data frame, normally returned by
  [`read_data()`](https://vyxugo.github.io/QuipuDocs/api/reference/read_data.md).

- fields:

  Character vector of template field names.

- mapping:

  Named list of field mapping entries.

- language:

  Either `"en"` (default) or `"es"` for automatic dates.

## Value

Data frame with mapped fields, preserved source columns and
`quipu_image_refs` metadata when applicable.

## Details

If at least one field draws from a data column, one output row is
created for each source row. Otherwise, exactly one document row is
created. Unmapped source columns remain available for naming generated
files. Embedded cell-image references retain their source-row alignment.

## Examples

``` r
data <- data.frame(Name = c("Ana", "Luis"), stringsAsFactors = FALSE)
mapping <- list(name = list(origin = "column", value = "Name"),
                date = list(origin = "today"))
apply_field_mapping(data, c("name", "date"), mapping, language = "es")
#>   name                    date
#> 1  Ana 28 de noviembre de 2026
#> 2 Luis 28 de noviembre de 2026
```
