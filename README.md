# QuipuDocs <img src="docs/assets/quipu-logo.png" align="right" width="100" alt="Quipu logo" />

<!-- badges: start -->
[![R CMD check](https://github.com/Vyxugo/quipu/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/Vyxugo/quipu/actions/workflows/R-CMD-check.yaml)
![Development](https://img.shields.io/badge/status-development-orange)
![R >= 4.1.0](https://img.shields.io/badge/R-%3E%3D%204.1.0-276DC3)
![License: GPL-3](https://img.shields.io/badge/license-GPL--3-blue)
<!-- badges: end -->

**QuipuDocs** is the open-source R package behind the Quipu local Shiny app for producing personalized Word documents and image-based certificates from structured data. A row can become a document. The name is inspired by the Andean **quipu (khipu)**, a recording system based on colored knotted cords.

**Development status:** Quipu is undergoing a breaking API refactor. Module integration, R tests, native Google Sheets images, and editor synchronization still require end-to-end verification. Do not use it for critical production workflows without validating the outputs.

> **Español:** QuipuDocs es un paquete de R con una aplicación Shiny local llamada Quipu para generar documentos y certificados a partir de tablas. Su nombre está inspirado en los quipus andinos. La reconstrucción y las pruebas de integración continúan en desarrollo.

## Features

- Generate personalized Word (`.docx`) documents and certificates from spreadsheet data.
- Import Excel, CSV, and authorized Google Sheets data, or enter values manually.
- Map `{{field}}` placeholders to columns, including image and QR fields.
- Design certificates with backgrounds, text, images, and QR codes in Quipu Studio.
- Preview individual records and generate PDF or Word files in batches.
- Convert Word documents to PDF with `dxpdf`; render certificates at configurable resolution, including 300 DPI.
- Use an English- or Spanish-language Shiny interface.

## Application

Open `quipu.Rproj` in RStudio, install development dependencies, then run:

```r
pkgload::load_all(".")
quipu()
```

To construct the Shiny object without starting the application:

```r
app <- quipu(run = FALSE)
```

To check the package after the refactor is fully integrated:

```r
devtools::document()
devtools::test()
devtools::check()
```

These commands are instructions, **not test results**. Do not edit `NAMESPACE` or the generated `.Rd` pages by hand.

## Workflow

1. Import Excel, CSV, Google Sheets (when authorized), pasted tables, or manual values.
2. Upload a Word (`.docx`) template with `{{field}}` markers or select a certificate background.
3. Map columns or manual values to the fields; configure image and QR output when appropriate.
4. Preview the result and generate individual documents or batches.

Word-to-PDF conversion uses `dxpdf`. In **Word → Settings**, select **Set up Python + dxpdf** to download a compatible, isolated Python environment if needed (internet required on first setup). Existing working installations remain usable. Remote image URLs must satisfy the application's HTTPS and validation rules. Native Google Sheets images require a separately configured OAuth client and Apps Script API executable.

## Example files

The examples now live in `inst/templates/`:

| Example | File |
| --- | --- |
| Excel data | `example_data.xlsx` |
| Word invitation | `invitation_letter.docx` |
| Certificate background | `certificate_background.png` |
| Certificate design | `certificate_design.json` |

```r
quipu_examples()
# Copy examples to a chosen directory:
quipu_examples(destination = "my_quipu_examples")
```

## Documentation

- [Project website](https://vyxugo.github.io/quipu/)
- [Features](docs/functions.html)
- [Guides](docs/guides.html)
- [Support and contributing](docs/support.html)
- [Source code and issues](https://github.com/Vyxugo/quipu)

The website in `docs/` is a **hand-authored static site**. `pkgdown` is configured to build into `pkgdown-site/` so that building package reference documentation does not overwrite the website.

## Language and architecture

- Code, functions and technical documentation are in English.
- The Shiny interface and user-visible errors are designed for English and Spanish.
- Public APIs use names such as `read_data()`, `generate_batch()`, `generate_qr()` and `quipu()`.
- No Chasqui compatibility aliases are maintained in active code.

## Name and cultural reference

The Andean quipu (khipu) used cords, color, position and knots as a record-keeping medium. The project takes inspiration from *organizing and connecting information*; it does not claim to recreate the historical recording system.

Learn more at the [Smithsonian National Museum of the American Indian](https://www.si.edu/collections/snapshot/quipu) and [Harvard Library](https://library.harvard.edu/about/news/2023-04-12/long-w-2-there-was-quipu-accounting-systems-incan-and-andean-peoples).

## Authors

[Victor-Hugo Baldera-Chapoñan](https://www.linkedin.com/in/victor-hugo-baldera-chapo%C3%B1an-35a350390/), [Yoel Diaz-Saucedo](https://www.linkedin.com/in/yoel-diaz-saucedo/), and [Flavio Lozano-Isla](https://www.linkedin.com/in/flozanoisla/).

**Project maintainers:** [Victor-Hugo Baldera-Chapoñan](https://www.linkedin.com/in/victor-hugo-baldera-chapo%C3%B1an-35a350390/) and [Yoel Diaz-Saucedo](https://www.linkedin.com/in/yoel-diaz-saucedo/).

## License

See `DESCRIPTION` and `LICENSE` for the package license. Assets from external sources retain their own attribution and license requirements.
