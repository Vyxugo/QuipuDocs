# Descarga de un documento individual

output$dl_uno <- downloadHandler(
  filename = function() {
    v <- valores_base(); cp <- campos()
    base <- if (length(cp) && nzchar(v[[cp[1]]] %||% "")) v[[cp[1]]] else "document"
    paste0(normalizar_nombre_descarga(base), ".", formato_descarga_individual())
  },
  content = function(file) {
    if (!plantilla_coincide_exportacion())
      stop("Choose a template for the selected export mode.", call. = FALSE)
    dpi_elegido <- if (identical(modo_exportacion(), "imagen"))
      quipu:::.validar_dpi_certificado(input$certificado_dpi) else 300L
    v <- valores_base()
    # `indices` preserves the selected row number when processing one record.
    if (!length(v)) v <- list(campo = "")
    res <- generar_uno(rv$plantilla, v, formatos = formato_descarga_individual(),
                       elementos = rv$elementos, patron_nombre = "doc",
                       indices = fila_sel(), qr_tam_cm = input$qr_cm %||% 3,
                       qr_fondo = input$qr_fondo %||% "white",
                       qr_color = input$qr_color %||% "#000000",
                       qr_borde = input$qr_borde %||% "match",
                       render_as = render_as_campos(),
                       image_options = image_options_campos(),
                       image_width_cm = 5,
                       image_height_cm = NULL,
                       image_cache_dir = if (any(render_as_campos() == "image") ||
                     (identical(rv$tipo, "imagen") && any(vapply(rv$elementos,
                       function(e) identical(e$tipo, "imagen"), logical(1)))))
                     obtener_cache_imagenes() else NULL,
                       allow_local_images = FALSE,
                       motor_pdf = "dxpdf", soffice_path = NULL,
                       permitir_word = FALSE, dpi = dpi_elegido)
    on.exit(unlink(res$dir, recursive = TRUE, force = TRUE), add = TRUE)
    if (length(res$archivos)) {
      if (!file.copy(res$archivos[1], file, overwrite = TRUE)) {
        stop("No se pudo copiar el documento generado.", call. = FALSE)
      }
    } else stop(paste(res$errores$mensaje, res$avisos), call. = FALSE)
  })
formato_descarga_individual <- function() {
  f <- formatos_seleccionados_exportacion()
  if (!length(f)) if (identical(modo_exportacion(), "word")) "docx" else "png" else f[1L]
}
normalizar_nombre_descarga <- function(x) {
  x <- gsub("[\\\\/:*?\"<>|\r\n\t]+", " ", x); x <- gsub("\\s+", "_", trimws(x))
  if (!nzchar(x)) "document" else substr(x, 1, 80)
}
