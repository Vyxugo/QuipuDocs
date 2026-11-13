# Changelog

## chasqui 0.3.0

- **QR codes**: new function
  [`generar_qr()`](https://vyxugo.github.io/chasqui/reference/generar_qr.md).
  In Word templates, fields named `{{qr}}` or `{{qr_...}}` are replaced
  by a QR image built from the column value (for example, links). They
  work inside boxes, tables and text boxes. Size is set with
  `qr_tam_cm`.
- In image certificates, `diseno_imagen(tipo = "qr")` draws a QR code
  (**+ Nuevo QR** button in the app).
- [`mapeo_automatico()`](https://vyxugo.github.io/chasqui/reference/mapeo_automatico.md)
  assigns the `enlace`, `link` or `url` column to QR fields without
  their own column.
- The app adapts to the template: every field gets its own card, and a
  field that fails (for example a QR link) no longer stops the other
  fields from loading. QR controls only appear when the template has QR
  fields.
- The whole app is now in English, with the look of the Tocapu app of
  huito (Bootswatch sandstone, cream bar, green titles).
- New website, following the huito website (Bootswatch sandstone,
  light/dark mode).
- Package messages are now in English.
- New package structure (`pkgdown/_pkgdown.yml`, `NEWS.md`,
  `vignettes/`, `scripts/`, `.github/`).
- New authors in `DESCRIPTION`.
- First version: Word official documents, image certificates and a Shiny
  app with live preview.
