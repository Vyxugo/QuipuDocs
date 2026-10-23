# Phase 5 — Deferred experimental Apps Script bridge

**Decision (October 2026):** The supported Google Sheets workflow accepts
ordinary cell-text HTTPS image URLs only. The Shiny Apps Script checkbox and
automatic bridge integration were removed. The ordinary `googlesheets4` reader
remains in use. Native `CellImage`, floating images and `=IMAGE(...)` formulas
are not supported in Shiny at this stage. Dynamic Word image insertion is
planned for phase 6. Excel in-cell images remain supported via phase 4.

The following code and setup notes are **retained as an inactive experiment**
for potential future integration, not as instructions for end users. No Cloud
project, API executable, or user OAuth bridge is needed in current Chasqui.


## Technical delivery

- `R/sheets_cell_images.R`: index from the native CellImage Apps Script bridge;
  on-demand validated image extraction; metadata fields shared with Excel.
- `inst/apps_script/chasqui_cell_images.gs`: deployed once as **Apps Script API
  executable**, invoked using OAuth belonging to the *calling user*.
- `R/datos.R`: opt-in reads both text and image indices through the same OAuth
  identity to avoid the process-global `googlesheets4` credential used by the
  legacy path. Preserves rows containing only native images.
- `inst/app/ui.R`, `inst/app/server.R`: no longer expose or invoke the
  experimental bridge; Google Sheets uses ordinary cell text and image URLs.

## Google Cloud setup prerequisites (not automated)

1. Create a **standard** Google Cloud project, enable Google Apps Script API.
2. Attach the Apps Script project to that SAME standard Cloud project.
3. Install `chasqui_cell_images.gs` and the explicit manifest in Apps Script;
   deploy as **API executable** (not an owner-run web app).
4. Configure an OAuth client for the same Cloud project with the scripts'
   declared scopes and consent, and a secure per-user token provider.
5. For hosted Shiny, set `CHASQUI_SHEETS_DEPLOYMENT_ID` on the **server** and
   configure `options(chasqui.sheets.session_token_provider = function(session)
   ...)` with a callback that retrieves only the current authenticated user's
   OAuth token. Do not use `gs4_token()` as a shared server-wide token.
6. For local API calls, supply `token_provider = function() <current token>`.
   The token refresh and OAuth browser sign-in are responsibilities of the
   installed OAuth client; Chasqui never stores tokens or temporary URLs.

## Acceptance checklist

- `devtools::test(filter = "phase5-sheets-cell-images")`, then the full suite
  and `devtools::check()` must pass on the user's Windows R installation.
- Connect an actual sheet with G2:G5 native CellImage via a per-user OAuth
  token and compare index vs original image; test access denied with a second
  user, an absent cell and a literal `IMAGE()` formula.
- Confirm image-only rows survive `leer_datos()` and Shiny's table preview.
- Disconnect and check that the session did not persist credentials or signed
  Google image URLs. Verify cleanup of image cache.

Offline tests **cannot** prove that Google OAuth consent / Cloud deployment is
configured correctly. This stage must remain integration-pending until the
live test is performed. Word/PNG insertion remains phase 6/7.
