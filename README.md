# Quipu

**Quipu** is an open-source R package with a local Shiny app for producing personalized Word documents and image-based certificates from structured data. A row can become a document. The name is inspired by the Andean **quipu (khipu)**, a recording system based on colored knotted cords.

**Development status:** Quipu is undergoing a breaking API refactor. Module integration, R tests, native Google Sheets images, and editor synchronization still require end-to-end verification. Do not use it for critical production workflows without validating the outputs.

> **Español:** Quipu es un paquete de R con una aplicación Shiny local para generar documentos y certificados a partir de tablas. Su nombre está inspirado en los quipus andinos. La reconstrucción y las pruebas de integración continúan en desarrollo.

## Try the app locally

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

## Main workflow

1. Import Excel, CSV, Google Sheets (when authorized), pasted tables, or manual values.
2. Upload a Word (`.docx`) template with `{{field}}` markers or select a certificate background.
3. Map columns or manual values to the fields; configure image and QR output when appropriate.
4. Preview the result and generate individual documents or batches.

Word-to-PDF conversion depends on `dxpdf` in Python. Remote image URLs must satisfy the application's HTTPS and validation rules. Native Google Sheets images require a separately configured OAuth client and Apps Script API executable.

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

## Documentation and project site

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

## License

See `DESCRIPTION` and `LICENSE` for the package license. Assets from external sources retain their own attribution and license requirements.
