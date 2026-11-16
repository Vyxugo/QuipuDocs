# Chasqui Phase 6 — Word image rendering (final sizing adjustment)

Phase 6 adds **Image** to real Word generation; the current UI remains in
English. This change extends the code base **after** the validated Phase 5 URL
patch. The package version is intentionally unchanged (`0.3.0.9003`).

## Supported resources

- **Google Sheets, CSV, pasted and manual tables:** direct public HTTPS image
  URLs whose server returns actual JPEG, PNG or WebP bytes (not a Drive preview
  page). Native Sheets `CellImage` and `=IMAGE(...)` remain unsupported.
- **Excel XLSX/XLSM:** supported in-cell image relationships (richData OOXML),
  or HTTPS URLs written as ordinary cell text. Images are resolved on demand.
  Floating DrawingML images are not supported by the in-cell reader.
- **Direct R calls:** local PNG/JPEG/WebP file paths, validated HTTPS URLs,
  or validated Chasqui resource records with `status="ok"` and `local_path`.

## Word template placement

Write the field `{{photo}}` in an ordinary paragraph (inline image), or inside
an ordinary **rectangle, rounded rectangle, ellipse** Word text box. Map the
source column under **Source** and select **Render as → Image**. Keep the field
alone inside shapes; additional text in the same shape is an explicit error.

- **Inside shapes:** `Fit` displays the entire image, while `Fill` crops to
  the shape. The Word figure size and outline remain unchanged.
- **Outside shapes:** each Image field has its own width (default 5 cm).
  Height is automatic, proportional to the original picture. The image is
  reduced when it would exceed the Word page or a declared table-cell width.
- **Inline images** stay in the original paragraph; Word still controls
  pagination, and pictures may cause a following item to move to another page.

The `image_options` argument to `rellenar_docx()` / `generar_lote()` accepts
`list(photo = list(width_cm = 5), oval = list(fit = "fill"))`. The general
`image_width_cm=5` is the fallback; `image_height_cm=NULL` by default and
can optionally serve as a maximum height. Existing Text and QR rendering is
unchanged. Saved JSON mappings store `image_width_cm` for inline fields and
`image_fit` for shapes.

Downloads occur during Word preview / generation, **never during import**.
A cache can be supplied with `crear_cache_imagenes()` and shared across one
batch. In Shiny the cache is session-scoped and is deleted when the session
ends. Invalid/missing image resources fail that document's row explicitly;
they do not silently become text or an incorrect image. The URL resolver's
maximum is 50 MiB per image; server quotas, memory and file formats impose
other limits. This is not unlimited image support.

## Word quick preview and mapping controls

The *Quick (text only)* preview is schematic and does not draw Word images,
shapes or page layout. It reads each textbox once, including documents that
contain both modern DrawingML (`mc:Choice`) and legacy VML (`mc:Fallback`)
representations. Image labels can show the applicable shape Fit/Fill or inline
width, without exposing the image source URL. The Word template remains intact.

Field controls depend on the actual marker location: a field only in a Word
shape shows **Shape image framing**; a field only in body text or a footer
shows **Image width outside shapes**. Both controls appear only when the same
marker is genuinely used both inside and outside Word shapes. Using the same
Excel column for multiple markers does not couple their sizes.

## Validation in RStudio

```r
devtools::load_all()
devtools::test(filter = "phase6-word-images")
devtools::test(filter = "phase6-image-sizing")
devtools::test(filter = "phase6-word-quick-preview")
devtools::test(filter = "phase2-render-word")
devtools::test(filter = "phase4-excel-cell-images")
devtools::test()
devtools::document()
devtools::check()
```

For manual Word visual verification, generate the fixture:

```r
devtools::load_all()
source("dev/VALIDAR_FASE6.R")
```

The file `tests/testthat/fixtures/phase6_word_images.docx` includes inline,
rectangular, elliptical, rounded and footer placeholders. Test first with a
local image. Open the output in Microsoft Word and verify all five images,
Text and QR; compare Fit/Fill. Then test a real Excel workbook with two rows
of distinct embedded photos, including preview-row switching, and a Sheets
column with HTTPS image URLs. Validate old QR-only templates for regressions.

## Deferred

Native Google Sheets `CellImage` via Apps Script, Google Drive view-only URLs,
Excel floating DrawingML, arbitrary Word freeform shapes, advanced positioning
and crop focal points, raster-certificate photo overlays (phase 7).

**This code has been prepared without an R runtime in the build environment.**
The package tests and real Microsoft Word appearance must be confirmed on
Windows before Phase 6 is marked complete.

Security: Shiny always sets `allow_local_images=FALSE`; a URL in a user-controlled
spreadsheet cannot cause the server to open an arbitrary local image file.
Direct local R users can use local paths by default.


## Final image sizing and fixed template assets

- Word shapes (`rect`, `roundRect`, `ellipse`) retain their original geometry
  and use per-field `fit` / `fill`.
- Inline image placeholders (body, header, footer) have independent `width_cm`
  values; 5 cm is the default. Height follows the photo's original aspect ratio.
  `image_height_cm` is an optional maximum, not a target height. The renderer
  reduces oversized inline pictures using page size and margins, and the cell
  width when Word specifies a fixed-width table cell. It does not promise to
  keep all content on one page: Word decides pagination.
- Template raster assets without an Image marker are never reprocessed or
  resized; verify that media bytes and existing relationships are unchanged.
- Configuration examples:

```r
image_options = list(
  foto = list(width_cm = 5),
  footer_photo = list(width_cm = 3),
  rect = list(fit = "fit"),
  oval = list(fit = "fill")
)
```

Legacy image fitting options supplied for inline fields are ignored to avoid
unintentional crop or letterboxing. These changes do not add Sheets native
CellImage support.
