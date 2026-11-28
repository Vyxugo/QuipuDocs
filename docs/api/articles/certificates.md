# Visual certificates

Quipu can compose certificates over a background image with text, image
and QR objects.

## Example assets

- `inst/templates/certificate_background.png`
- `inst/templates/certificate_design.json`
- `inst/templates/example_data.xlsx`

``` r

example_dir <- quipu_examples()
file.path(example_dir, "certificate_design.json")
```

## Design workflow

Add objects, bind fields, adjust their visual properties and preview the
certificate. The design JSON stores the background and elements; the
sample references `certificate_background.png`.

## Export

The rendering pipeline supports image and PDF outputs. Check page
sizing, DPI and font availability before generating real documents.
Interactive canvas positioning needs regression testing after module
refactor.
