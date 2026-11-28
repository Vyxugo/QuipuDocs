# Rasterize the first page of a Word document as PNG

Converts with dxpdf and uses `pdftoppm` or the PDF support of magick.

## Usage

``` r
convert_docx_to_png(file, output_dir = dirname(file))
```

## Arguments

- file:

  One DOCX file path.

- output_dir:

  Folder for the PNG output.

## Value

Path to the resulting PNG file.
