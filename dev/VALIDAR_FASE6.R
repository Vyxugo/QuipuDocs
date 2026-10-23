# Run in the Chasqui RStudio project after devtools::load_all().
# Creates one example document without network access.
plantilla <- "tests/testthat/fixtures/phase6_word_images.docx"
stopifnot(file.exists(plantilla))
foto <- tempfile(fileext = ".png")
magick::image_write(
  magick::image_blank(200, 120, color = "#3366CC"), foto, format = "png")
salida <- file.path(tempdir(), "chasqui_phase6_manual.docx")
chasqui::rellenar_docx(
  plantilla, list(nombre = "Ana", foto = foto, rect = foto, oval = foto,
                 rounded = foto, footer_photo = foto,
                 qr_link = "https://example.org/test"), salida,
  render_as = c(foto = "image", rect = "image", oval = "image",
                rounded = "image", footer_photo = "image", qr_link = "qr"),
  image_options = list(foto = list(width_cm = 5),
                       footer_photo = list(width_cm = 3),
                       rect = list(fit = "fit"),
                       oval = list(fit = "fill"),
                       rounded = list(fit = "fill")))
message("Phase 6 test Word saved to: ", salida)
if (nzchar(chasqui::buscar_soffice())) {
  pdf <- chasqui::docx_a_pdf(salida, tempdir())
  if (length(pdf)) message("PDF preview: ", pdf[[1L]])
}
