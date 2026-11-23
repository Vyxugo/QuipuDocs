# quipu 0.3.0.9004 (development)

## Reconstruction in progress

- Standardized the package name and active public API around Quipu and English function names.
- Reorganized Shiny server modules and frontend resources into descriptive paths.
- Introduced centralized English/Spanish user-facing messages and a language selector.
- Reviewed Word, PDF, QR, image, mapping and batch generation modules; functional integration tests remain pending.
- Prepared revised test suites for R and JavaScript; historic behavior coverage is not yet fully restored.
- Reworked the hand-authored project site with a cultural introduction, carousel, responsive layout and English/Spanish content.
- Renamed example resources to `inst/templates/` with English file names.
- Updated technical guides and configured pkgdown to build separately from the custom website.

## Breaking changes

- Legacy Chasqui entry points and compatibility aliases are not supported.
- Public functions and some arguments now use English names.
- Example assets and application paths have changed; consumers must be updated together.
- Saved configurations and designs may require regeneration under new schemas.

## Validation status

- Website assets, JavaScript and references are checked statically and in browser-based checks when available.
- `R CMD check`, testthat, Google OAuth, PDF conversion and interactive Shiny behavior require final verification in RStudio.

Earlier development history remains available in Git commits and tags.
