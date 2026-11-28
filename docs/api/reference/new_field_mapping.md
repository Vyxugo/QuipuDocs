# Create a field mapping

Stores the template field, source, detected content, chosen render type,
and additional options in a `quipu_field_mapping` object.

## Usage

``` r
new_field_mapping(
  field,
  source = NULL,
  detected_content = "text",
  render_as = NULL,
  options = list()
)
```

## Arguments

- field:

  A non-empty template field name.

- source:

  An optional non-empty source name or identifier.

- detected_content:

  A detected content type, such as `"text"`, `"web_url"`, or
  `"image_url"`.

- render_as:

  An optional render type; inferred when `NULL`.

- options:

  A list of field-specific options.

## Value

A `quipu_field_mapping` object.
