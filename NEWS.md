* Phase 6 (development): insert PNG/JPEG/WebP image resources in Word via per-field Image rendering; keep existing rectangles, rounded rectangles and ellipses, Fit/Fill framing, inline size, image-only Excel rows, on-demand HTTPS cache, session-safe previews, batch-level errors and Text/QR compatibility. R CMD check pending on Windows.
# chasqui 0.3.0.9003 (development)
* Phase 5 (supported workflow): Google Sheets uses ordinary cell-text HTTPS image URLs via googlesheets4 and the phase-3 image resolver. The Apps Script native CellImage prototype is retained separately but disabled in Shiny, pending future real-account integration tests. No Google Cloud setup is required for users.
* Phase 4 (development): recognize embedded Excel in-cell images by following OOXML value metadata and richData relationships to exact sheet/cell resources; preserve image-only rows; extract verified media on demand. Floating images and IMAGE() network formulas remain unsupported.

* Phase 2 (development): per-field Word `Source` and `Render as` selectors (Text / QR code / Image); Text/QR override independent of names, bounded source inference and JSON persistence. Image insertion implemented in phase 6.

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
