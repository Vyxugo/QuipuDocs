# chasqui 0.3.0.9003 (development)
* Phase 2 (development): per-field Word `Source` and `Render as` selectors (Text / QR code / Image); Text/QR override independent of names, bounded source inference and JSON persistence. Image insertion follows in phase 6.

* `chasqui::chasqui()` is the sole public Shiny app launcher. The previous
  launcher name was removed from the exported API; argument behavior
  (`ejecutar`, `...`) remains unchanged.

* Word QR fields now work in document headers and footers, using separate media
  relationships for each OOXML part.
* Supported DrawingML text-box shapes automatically use their configured
  dimensions and retain their anchored placement. Legacy VML square shapes are
  also recognized; rectangular VML shapes report a clear unsupported-case error.
* Existing QR media names and relationship IDs are preserved without collisions.
* The QR quiet zone defaults to four modules.
* Image-to-PDF output is an actual A4 page with the image scaled proportionally.
* Partial Word-to-PDF batch failures are reported per document.
* The existing Word template and its QR fields remain compatible.

# chasqui 0.3.0

* **QR codes**: new function `generar_qr()`. In Word templates, fields named `{{qr}}` or `{{qr_...}}` are
  replaced by a QR image built from the column value (for example, links). They work inside boxes, tables
  and text boxes. Size is set with `qr_tam_cm`.
* In image certificates, `diseno_imagen(tipo = "qr")` draws a QR code (**+ Nuevo QR** button in the app).
* `mapeo_automatico()` assigns the `enlace`, `link` or `url` column to QR fields without their own column.
* The app adapts to the template: every field gets its own card, and a field that fails (for example a QR link)
  no longer stops the other fields from loading. QR controls only appear when the template has QR fields.
* The whole app is now in English, with the look of the Tocapu app of huito (Bootswatch sandstone, cream bar, green titles).
* New website, following the huito website (Bootswatch sandstone, light/dark mode).
* Package messages are now in English.
* New package structure (`pkgdown/_pkgdown.yml`, `NEWS.md`, `vignettes/`, `scripts/`, `.github/`).
* New authors in `DESCRIPTION`.
* First version: Word official documents, image certificates and a Shiny app with live preview.

- Phase 3: on-demand public HTTPS image retrieval (PNG/JPEG/WebP), checked DNS, size and MIME limits, validated redirects, and private temporary cache. Word and certificate image insertion remain future phases.
