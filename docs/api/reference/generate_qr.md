# Generate a QR code as an image or PNG file

Encodes a text value into a QR code. Uses a four-module quiet zone by
default. Colours can be named R colours or hexadecimal values, including
an alpha channel (for example, `"#FFFFFF00"`). If `file` is omitted, the
generated `magick-image` object is returned without writing to disk.

## Usage

``` r
generate_qr(
  text,
  file = NULL,
  size = 400L,
  color = "#000000",
  background = "#FFFFFF",
  margin = 4L,
  correction = "M"
)
```

## Arguments

- text:

  A single non-empty text value to encode.

- file:

  Optional destination path ending in `.png`.

- size:

  Output image width and height in pixels (1 to 8192).

- color:

  Colour of dark QR modules; defaults to black.

- background:

  Colour of light modules; defaults to white.

- margin:

  Non-negative integer of blank modules around the QR symbol.

- correction:

  Error correction level: `"L"`, `"M"`, `"Q"` or `"H"`.

## Value

A `magick-image` object, invisibly if saved to `file`.

## Details

All expected failures use localizable Quipu condition keys. Shiny
callers should format caught conditions with
[`format_quipu_condition()`](https://vyxugo.github.io/QuipuDocs/api/reference/format_quipu_condition.md)
and the language selected for that session.

## Examples

``` r
image <- generate_qr("https://github.com/Vyxugo/QuipuDocs")
generate_qr("https://example.org", tempfile(fileext = ".png"))
```
