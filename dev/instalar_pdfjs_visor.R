# Uso opcional para disponer del visor persistente sin conexion a Internet:
# Desde la raiz del proyecto: Rscript dev/instalar_pdfjs_visor.R
# Descarga solamente la libreria oficial pdfjs-dist, bajo licencia Apache-2.0.
# En ausencia de descarga Quipu sigue ofreciendo el visor PDF nativo.
version <- "6.5.438"
raiz <- getwd()
destino <- file.path(raiz, "inst", "app", "www", "pdfjs")
if (!file.exists(file.path(raiz, "DESCRIPTION")) ||
    !dir.exists(file.path(raiz, "inst", "app", "www")))
  stop("Ejecuta este script desde la raiz del proyecto Quipu.")
dir.create(destino, showWarnings = FALSE, recursive = TRUE)
base <- paste0("https://cdn.jsdelivr.net/npm/pdfjs-dist@", version, "/build/")
for (nombre in c("pdf.mjs", "pdf.worker.mjs")) {
  temporal <- tempfile(fileext = ".mjs")
  utils::download.file(paste0(base, nombre), temporal, mode = "wb", quiet = FALSE)
  if (!file.exists(temporal) || file.info(temporal)$size < 100000L)
    stop("No se descargo una biblioteca PDF.js valida: ", nombre)
  destino_final <- file.path(destino, nombre)
  if (!file.copy(temporal, destino_final, overwrite = TRUE))
    stop("No se pudo guardar ", destino_final)
  unlink(temporal)
  message("PDF.js guardado en: ", destino_final)
}
writeLines(c("PDF.js 6.5.438", "https://github.com/mozilla/pdf.js",
             "Licencia: Apache-2.0", "Se conserva el aviso de licencia de Mozilla PDF.js."),
           file.path(destino, "AVISO_PDFJS.txt"))
