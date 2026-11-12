# Chasqui — DATA import UI (Phase 8)

- Upload and all four data sources retain the original input IDs.
- **Load data** stays in the DATA tab, including example data and template actions.
- Only **Continue to template** (`ir_plantilla`) changes the navigation.
- Summary shows rows, columns, and available embedded Excel images.
- DT has horizontal scrolling, its own vertical scrolling area and concise cell tooltips.
- Errors from import are shown inside DATA while preserving existing notifications.
- Manual-table editing, Google Sheets, .xlsx/.xls/.csv/.tsv and embedded images are unchanged.
- No changes to DOCX, ImageMagick, rendering, JSON or export engines.

## Apply

```sh
git -c core.whitespace=cr-at-eol apply --check Chasqui_Fase8_Data_UI.patch
git -c core.whitespace=cr-at-eol apply Chasqui_Fase8_Data_UI.patch
```

## Test

```r
devtools::load_all()
devtools::test(filter = "phase8-data-import-ui")
devtools::test()
devtools::check()
```

Manual acceptance: upload Excel/CSV and click Load data; view summary and table, still on DATA; click Continue to template only when ready. Repeat with Google Sheets, pasted rows, manual table and each example. Verify embedded Excel images are still available for mapping.
