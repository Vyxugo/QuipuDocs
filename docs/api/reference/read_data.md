# Read data from Excel, CSV, TSV or Google Sheets

Loads one record per document, preserving literal text and leading
zeros. True Excel date cells are formatted using `language`; other cell
values are not translated. Empty rows are removed, except those
containing embedded in-cell images. Such images are indexed, not
downloaded.

## Usage

``` r
read_data(
  source,
  sheet = 1,
  private = FALSE,
  original_filename = NULL,
  sheets_images = FALSE,
  sheets_deployment_id = NULL,
  sheets_token_provider = NULL,
  sheets_token = NULL,
  language = "en"
)
```

## Arguments

- source:

  A local Excel, CSV or TSV path, or a Google Sheets URL.

- sheet:

  Sheet name or one-based position (default `1`).

- private:

  Whether the Google Sheet requires authorization.

- original_filename:

  Original name of an extensionless Shiny upload.

- sheets_images:

  Enable experimental native Sheets cell-image indexing.

- sheets_deployment_id:

  Apps Script API deployment ID.

- sheets_token_provider:

  Per-user OAuth token provider for the bridge.

- sheets_token:

  Previously authorized private Google Sheets token.

- language:

  Date language, either `"en"` or `"es"`.

## Value

A `data.frame` with one row per document. Embedded-image metadata is
attached using `quipu_*` attributes when present.

## Details

Native Google Sheets cell images require an optional Apps Script bridge.
The standard Shiny workflow reads public HTTPS image URLs as text.

## Examples

``` r
table <- data.frame(name = c("Ana", "Luis"), code = c("001", "002"))
csv <- tempfile(fileext = ".csv")
utils::write.csv(table, csv, row.names = FALSE)
read_data(csv)
#>   name code
#> 1  Ana  001
#> 2 Luis  002
```
