# Execute from the source root, after extracting the project.
# This script validates the INSTALLED package, not just load_all().

if (!requireNamespace("pak", quietly = TRUE)) {
  stop("Se requiere pak para esta prueba: install.packages('pak')", call. = FALSE)
}

pak::local_install(".", dependencies = NA)

app_dir <- system.file("app", package = "chasqui", mustWork = TRUE)
examples <- chasqui::chasqui_ejemplos()
required_app <- c("global.R", "ui.R", "server.R",
                  "www/chasqui.css", "www/chasqui.js", "www/chakana.svg")
required_examples <- c("datos_ejemplo.xlsx", "oficio_invitacion.docx",
                       "certificado_fondo.png", "certificado_diseno.json")

stopifnot(
  all(file.exists(file.path(app_dir, required_app))),
  all(file.exists(file.path(examples, required_examples))),
  inherits(chasqui::chasqui(ejecutar = FALSE), "shiny.appobj")
)

# Verify that resources are independent of the current directory.
old <- getwd()
tryCatch({
  setwd(tempdir())
  stopifnot(file.exists(file.path(chasqui::chasqui_ejemplos(),
                                 "oficio_invitacion.docx")))
}, finally = setwd(old))

cat("OK: paquete instalado, app, recursos y rutas verificadas.\n")
cat("Prueba visual: chasqui::chasqui()\n")
cat("Comprobacion automatica: devtools::check()\n")
