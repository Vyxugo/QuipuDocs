# Create a certificate element

Coordinates are percentages of the certificate background. The position
identifies the center of the object's box; alignment affects only text
inside the box. Only the current Quipu object schema is accepted.

## Usage

``` r
new_certificate_element(
  text,
  x = 50,
  y = 50,
  size = 24,
  color = "#000000",
  alignment = "center",
  font = "serif",
  bold = FALSE,
  italic = FALSE,
  text_width = 0,
  type = "text",
  image_width = 20,
  image_height = 25,
  image_fit = "fit",
  qr_background = "white",
  id = NULL,
  text_height = 0,
  source_column = NULL
)
```

## Arguments

- text:

  Text or a `{{field}}` marker.

- x, y:

  Position of the box center, from 0 to 100 percent.

- size:

  Text size or QR size, relative to a 1000-pixel-wide canvas.

- color:

  Hexadecimal color using six digits.

- alignment:

  Text alignment within the box.

- font:

  Font family or installed font name.

- bold, italic:

  Text styling flags.

- text_width, text_height:

  Text box dimensions in percent; zero is auto.

- type:

  Element type: `text`, `qr`, or `image`.

- image_width, image_height:

  Image box dimensions in percent.

- image_fit:

  `fit` preserves the full image; `fill` crops it.

- qr_background:

  QR background color mode.

- id:

  Stable element identifier; generated when omitted.

- source_column:

  Optional column assigned to this image or QR object.

## Value

A certificate element with its own revision number.
