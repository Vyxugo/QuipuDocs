# QuipuDocs <img src="docs/assets/quipu-logo.png" align="right" width="100" alt="Quipu logo" />

<!-- badges: start -->
[![R CMD check](https://github.com/Vyxugo/QuipuDocs/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/Vyxugo/QuipuDocs/actions/workflows/R-CMD-check.yaml)
![Development](https://img.shields.io/badge/status-development-orange)
![R >= 4.1.0](https://img.shields.io/badge/R-%3E%3D%204.1.0-276DC3)
![License: GPL-3](https://img.shields.io/badge/license-GPL--3-blue)
<!-- badges: end -->

**QuipuDocs** is the open-source R package behind the Quipu local Shiny app for producing personalized Word documents and image-based certificates from structured data. A row can become a document. The name is inspired by the Andean **quipu (khipu)**, a recording system based on colored knotted cords.

**Development status:** QuipuDocs is under active development. Do not use it for critical production workflows without validating the outputs.

> **Español:** QuipuDocs es un paquete de R con una aplicación Shiny local llamada Quipu para generar documentos y certificados a partir de tablas. Su nombre está inspirado en los quipus andinos.

## Features

- Generate personalized Word (`.docx`) documents and certificates from spreadsheet data.
- Import Excel, CSV, and authorized Google Sheets data, or enter values manually.
- Map `{{field}}` placeholders to columns, including image and QR fields.
- Design certificates with backgrounds, text, images, and QR codes in Quipu Studio.
- Preview individual records and generate PDF or Word files in batches.
- Convert Word documents to PDF with `dxpdf`; render certificates at configurable resolution, including 300 DPI.
- Format a scientific manuscript with a journal's own Word template, without changing its text.
- Use an English- or Spanish-language Shiny interface.

## Installation

Install the released version from CRAN:

```r
install.packages("QuipuDocs")
```

Or install the development version from GitHub with `pak`:

```r
if (!requireNamespace("pak", quietly = TRUE)) {
  install.packages("pak")
}

pak::pkg_install("Vyxugo/QuipuDocs")
```

## Getting started

Load the package and launch the application:

```r
library(QuipuDocs)
quipu()
```

The app opens in your browser and runs locally on your computer.

## Development

To work on the package itself, open `QuipuDocs.Rproj` in RStudio and run:

```r
pkgload::load_all(".")
devtools::document()
devtools::test()
devtools::check()
```

Do not edit `NAMESPACE` or the generated `.Rd` pages by hand.

## Workflow

1. Import Excel, CSV, Google Sheets (when authorized), pasted tables, or manual values.
2. Upload a Word (`.docx`) template with `{{field}}` markers or select a certificate background.
3. Map columns or manual values to the fields; configure image and QR output when appropriate.
4. Preview the result and generate individual documents or batches.

Word-to-PDF conversion uses `dxpdf`. In **Word → Settings**, select **Set up Python + dxpdf** to download a compatible, isolated Python environment if needed (internet required on first setup). Existing working installations remain usable. Remote image URLs must satisfy the application's HTTPS and validation rules. Native Google Sheets images require a separately configured OAuth client and Apps Script API executable.

## Journal manuscripts

Open the **Manuscript** tab, upload your manuscript and the journal's Word template, review the recognized parts, and download the result as Word. From R:

```r
parts <- read_manuscript("manuscript.docx")
format_manuscript("manuscript.docx", "journal_template.docx", "formatted.docx",
                  parts = parts)
```

Only the format changes. Citation styles are not converted: set them in Zotero, Mendeley or EndNote first. Three general templates are included (similar to Frontiers, double-spaced submission and article style); download the official template of a journal from its website.

## Online app

Try Quipu without installing anything: visit <https://vyxugo.github.io/QuipuDocs/> and choose **Open the online app**. It runs inside your browser, so your files are not uploaded to a server. The first visit takes one to two minutes while R loads. There, Word documents are shown page by page. For letters, **Save as PDF** uses the print window of your browser; the installed package creates the PDF directly and is closer to Word.

The online app lives in `docs/app/`. Rebuild it after changing the package with `Rscript dev/build_web_app.R`.

## Example files

The examples now live in `inst/templates/`:

| Example | File |
| --- | --- |
| Excel data | `example_data.xlsx` |
| Word invitation | `invitation_letter.docx` |
| Certificate background | `certificate_background.png` |
| Certificate design | `certificate_design.json` |
| Example manuscript | `manuscript_example.docx` |
| Manuscript templates | `manuscript_frontiers.docx`, `manuscript_submission.docx`, `manuscript_article.docx` |

```r
quipu_examples()
# Copy examples to a chosen directory:
quipu_examples(destination = "my_quipu_examples")
```

## Documentation

- [Project website](https://vyxugo.github.io/QuipuDocs/)
- [Features and function reference](https://vyxugo.github.io/QuipuDocs/functions.html)
- [Guides](https://vyxugo.github.io/QuipuDocs/guides.html)
- [Support and contributing](https://vyxugo.github.io/QuipuDocs/support.html)
- [Source code and issues](https://github.com/Vyxugo/QuipuDocs)

The website in `docs/` is a **hand-authored static site**. Function reference pages are generated into `docs/reference/` with `Rscript dev/build_site_reference.R`. `pkgdown` builds into the git-ignored `pkgdown-site/` folder for local previews only.

## Language and architecture

- Code, functions and technical documentation are in English.
- The Shiny interface and user-visible errors are designed for English and Spanish.
- Public APIs use names such as `read_data()`, `generate_batch()`, `generate_qr()` and `quipu()`.
- No Chasqui compatibility aliases are maintained in active code.

## Name and cultural reference

The Andean quipu (khipu) used cords, color, position and knots as a record-keeping medium. The project takes inspiration from *organizing and connecting information*; it does not claim to recreate the historical recording system.

Learn more at the [Smithsonian National Museum of the American Indian](https://www.si.edu/collections/snapshot/quipu) and [Harvard Library](https://library.harvard.edu/about/news/2023-04-12/long-w-2-there-was-quipu-accounting-systems-incan-and-andean-peoples).

## Authors

[Victor-Hugo Baldera-Chapoñan](https://www.linkedin.com/in/victor-hugo-baldera-chapo%C3%B1an-35a350390), [Yoel Diaz-Saucedo](https://www.linkedin.com/in/yoel-diaz-saucedo), and [Flavio Lozano-Isla](https://www.linkedin.com/in/flozanoisla).

## License

QuipuDocs is licensed under GPL-3, as declared in `DESCRIPTION`. See the [GNU GPL version 3](https://www.gnu.org/licenses/gpl-3.0.html). Lucide SVG icons retain their own license notices in `inst/app/www/icons/LICENSE-lucide.txt`.
