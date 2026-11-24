# Quipu PDF benchmarks

These scripts call the existing Quipu generators from RStudio. They do not
change Quipu's application, output engines, or installed package code.

## Run from the package root

```r
devtools::load_all()
source("dev/benchmarks/benchmark_quipu.R")
```

Use the local **CSV or XLSX export** of the 200-row Google Sheet for repeatable
results. This separates Google network/authentication time from PDF generation:

```r
sheet_file <- "D:/data/quipu_datos_prueba_200_filas.xlsx"

word_baseline <- run_quipu_benchmark(
  "word", source = sheet_file, sheet = 1L, rows = 10L
)

certificate_baseline <- run_quipu_benchmark(
  "certificate", source = sheet_file, sheet = 1L,
  rows = 10L, dpi = 300L
)
```

Use `rows = c(10L, 50L, 200L)` after the 10-row tests have passed.

To load Google Sheets directly, Quipu uses `googlesheets4`; authorization may
be required. The screenshot shows the 200-row data in **Hoja 2**:

```r
sheet_url <- paste0(
  "https://docs.google.com/spreadsheets/d/",
  "1_0gqtK-GOXFQQy4vG815pL5VRl05VI2qgU8TS8XtfbQ/edit"
)
word_baseline <- run_quipu_benchmark(
  "word", source = sheet_url, sheet = "Hoja 2",
  private = TRUE, rows = 10L
)
```

For phase timings, use `mode = "stages"`. Word measures DOCX preparation,
PDF preparation, the `dxpdf` batch conversion, and ZIP creation. Certificate
measures Magick composition, PDF writing, and ZIP creation:

```r
word_phases <- run_quipu_benchmark(
  "word", source = sheet_file, sheet = 1L,
  rows = 10L, mode = "stages"
)
certificate_phases <- run_quipu_benchmark(
  "certificate", source = sheet_file, sheet = 1L,
  rows = 10L, mode = "stages", dpi = 300L
)
```

The full `batch` mode uses `generate_batch()` exactly. The stage mode is a
separate diagnostic run and deliberately bypasses some batch-level validation;
its durations should not be added to the full batch time as if both were the
same execution. The certificate stage mode reuses one image cache.

To profile R functions during a full batch, set `profile = TRUE` and read
`r_profile_top.csv`. This is R's sampled profile, **not a wall-time profile of
the Python subprocesses**.

The packaged Word fixture contains image and QR markers. `imagen` is rendered
as an image, and `qr_enlace` is matched automatically to `enlace`. Unmapped
Word fields (including `numero` and `expediente` when absent from the source)
are left blank; if your UI maps `numero` to `fecha`, reproduce it using
`field_sources = c(numero = "fecha")`.

The bundled certificate design is an **example**, not necessarily your current
Studio design. To benchmark the exact Studio layout, first export its design
JSON, then pass the path:

```r
certificate_baseline <- run_quipu_benchmark(
  "certificate", source = sheet_file, sheet = 1L,
  rows = 10L, dpi = 300L,
  certificate_design = "D:/data/my_certificate_design.json"
)
```

Results, PDFs, ZIPs, and CSV reports are saved under a dedicated subdirectory
of the R session's `tempdir()` by default. Supply `output_root` with a path
outside the repository to preserve them after RStudio closes. Do not commit
output PDFs or personal spreadsheet data.

## Smoke check

```r
devtools::load_all()
source("dev/benchmarks/test_benchmark_quipu.R")
```

Finally run the existing regression suite:

```r
devtools::test()
```
