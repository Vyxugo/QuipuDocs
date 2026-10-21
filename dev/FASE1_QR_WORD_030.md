# Chasqui 0.3.0 — Phase 1: Word QR finalization (candidate)

This patch was prepared against the uploaded ZIP (`0.3.0.9003`). It has **not** been
run using R in the preparation environment; do not commit it as complete before
running the R and Word acceptance tests below.

## Changes

- Preserve `wps:wsp` modern shape, geometry, fill, outline and anchor: insert a
  QR image inside the existing text box instead of replacing `a:graphicData`.
- Preserve legacy square `v:shape` VML image fill behavior. Rectangular VML
  now receives a clear English error instead of distorting QR.
- Center modern Word QR by zeroing text insets and centering paragraph/vertical
  text alignment. Rectangle uses shorter side; ellipse uses its inscribed square;
  rounded rectangle uses a conservative safe area. Unsupported geometry errors.
- Add optional white (default) or transparent QR background for Word, preview,
  batch generation and the Shiny UI. Existing `{{qr_...}}` behavior is retained.
- Keep part-scoped image relationships, existing logos and ZIP packaging logic.

## Step-by-step testing in RStudio (on branch develop)

1. Back up the project, stop the running Shiny app, and inspect `git status`.
2. Apply the patch (see accompanying instructions) and review `git diff`.
3. Run `devtools::test()` (or `testthat::test_local()`). **All** old and new tests must pass.
4. Run `devtools::check()`. Require 0 ERROR, 0 WARNING, 0 NOTE before commit.
5. Install with `pak::local_install(".", dependencies = NA)`; restart R.
6. Open `chasqui::chasqui()` and test the example Word template and user's
   original Word template. Generate one DOCX and inspect in Microsoft Word.
7. Test 4 x 4 cm square, 3.44 x 4.21 cm modern rectangle, ellipse/circle, square VML shape,
   QR outside shape, text, header/footer and fixed logos/images.
8. Compare `QR background: White` vs `Transparent` on a light solid fill and
   scan printed and screen QR with a mobile phone. Use White as default.
9. Confirm the generated DOCX opens in Microsoft Word without repair messages,
   all positions/outlines are unchanged, and the QR itself is square, centered
   and scannable. Note: the QR black modules appear smaller due to quiet zone.
10. Test Preview, single-download and batch ZIP. Changing the background option
    should invalidate any previously generated batch result.

## Known scope constraints

- `wps:wsp` Word shapes with rectangle/ellipse/roundRect geometry and square VML
  shapes are supported by the patch candidate. Rectangular VML is rejected;
  other OOXML types and nested/group/rotated shapes need validation.
- Centering via text box and inline drawing is a Word-rendering-sensitive
  layout change. Word visual verification is a release gate; XML-only tests
  cannot guarantee visual alignment.
- Transparent quiet zones may become unscannable on patterned or dark fills.
- This patch deliberately does not change image-in-cell extraction, Google Sheets,
  picture embedding, PDF conversion or the legacy deploy/ copy.
