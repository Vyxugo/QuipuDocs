# Infer a field render type from detected content

Web links default to QR codes. Image URLs and embedded images default to
images. Other content, including unknown content, defaults to text.

## Usage

``` r
infer_render_type(detected_content)
```

## Arguments

- detected_content:

  A single detected content label.

## Value

`"text"`, `"qr"`, or `"image"`.
