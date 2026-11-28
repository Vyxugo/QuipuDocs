# Save a certificate design

Saves the Quipu design schema (version 3). The background is referenced
by its filename; the exported image is not embedded in the JSON
document.

## Usage

``` r
save_design(elements, file, background = "")
```

## Arguments

- elements:

  Certificate elements created by
  [`new_certificate_element()`](https://vyxugo.github.io/QuipuDocs/api/reference/new_certificate_element.md).

- file:

  Destination JSON path.

- background:

  Optional background image filename.

## Value

The destination path, invisibly.
