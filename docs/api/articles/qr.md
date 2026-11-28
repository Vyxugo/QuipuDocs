# QR codes and image resources

Quipu can generate QR codes and insert them into supported Word or
certificate workflows.

``` r

library(QuipuDocs)
generate_qr("https://example.org", file = "example-qr.png")
```

## Image inputs

Supported images and remote HTTPS resources are validated for format,
size and safety. Google Sheets native images additionally require OAuth
and the Apps Script API bridge.

## Example Word asset

The sample Word file is `inst/templates/invitation_letter.docx`.

## Troubleshooting

Check that resource URLs are publicly reachable, inputs have valid
formats and private tokens are never added to bug reports.
