# Generación por lotes y descarga de resultados

# Invalidar resultados al editar las fuentes; los archivos anteriores se
# eliminan al cerrar la sesión, pero dejan de estar disponibles para descargar.
observeEvent(list(rv$datos, rv$plantilla, rv$campos_word, rv$elementos,
                  mapeo(), render_as_campos(), image_options_campos(),
                  input$tipo, input$formatos, input$nombre_zip, input$prueba,
                  input$certificado_dpi,
                  input$qr_cm, input$qr_fondo, input$qr_color,
                  input$qr_borde), {
  rv$resultado <- NULL
}, ignoreInit = TRUE)

observeEvent(input$generar, {
  if (!plantilla_coincide_exportacion())
    return(aviso("Choose a template for the currently selected Word or Certificate mode."))
  formatos_elegidos <- formatos_seleccionados_exportacion()
  if (!length(formatos_elegidos)) return(aviso("Choose at least one output format for this mode."))
  dpi_elegido <- if (identical(modo_exportacion(), "imagen"))
    tryCatch(quipu:::.validar_dpi_certificado(input$certificado_dpi),
      error = identity) else 300L
  if (inherits(dpi_elegido, "error")) return(aviso(conditionMessage(dpi_elegido)))
  datos <- tryCatch(datos_map(if (isTRUE(input$prueba)) 1 else NULL), error = function(e) e)
  if (inherits(datos, "error")) return(aviso(conditionMessage(datos)))
  # El nombre visible define el paquete ZIP, no los nombres internos de cada
  # documento. Estos últimos siguen siendo únicos por fila.
  nombre_paquete <- .qp_nombre_paquete(input$nombre_zip %||% "", modo_exportacion())
  directorio_salida <- tempfile("chasqui_salida_")
  registrar_temporal(c(directorio_salida, paste0(directorio_salida, ".zip")))
  resultado_lote <- NULL
  withProgress(message = "Generating documents...", value = 0, {
    resultado_lote <- tryCatch(
      generar_lote(datos, rv$plantilla, directorio_salida, formatos = formatos_elegidos, patron_nombre = NULL,
                   elementos = rv$elementos, progreso = function(i, n) incProgress(1 / (n + 1)), comprimir = TRUE,
                   qr_tam_cm = input$qr_cm %||% 3,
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
                   motor_pdf = "dxpdf", soffice_path = NULL, permitir_word = FALSE,
                   dpi = dpi_elegido),
      error = function(e) e)
  })
  if (inherits(resultado_lote, "error")) return(aviso(conditionMessage(resultado_lote)))
  resultado_lote$nombre_zip <- nombre_paquete
  rv$resultado <- resultado_lote
})
# Nombre de archivo seguro y portátil; el usuario puede omitirlo.
.qp_nombre_paquete <- function(nombre, modo = "word") {
  if (length(nombre) != 1L || is.na(nombre)) nombre <- ""
  nombre <- trimws(as.character(nombre))
  nombre <- sub("[.]zip$", "", nombre, ignore.case = TRUE)
  nombre <- gsub("[^[:alnum:]_. -]+", "_", nombre)
  nombre <- gsub("[[:cntrl:]]+", "", nombre)
  nombre <- gsub("[. ]+$", "", trimws(nombre))
  nombre <- trimws(substr(nombre, 1L, 80L))
  if (!nzchar(nombre) || nombre %in% c(".", "..")) {
    nombre <- if (identical(modo, "imagen")) "Quipu_Certificates" else "Quipu_Word"
  }
  paste0(nombre, ".zip")
}

output$qp_zip_ready <- reactive({
  r <- rv$resultado
  !is.null(r) && !is.null(r$zip) && length(r$zip) == 1L &&
    file.exists(r$zip) && isTRUE(file.info(r$zip)$size > 0)
})
outputOptions(output, "qp_zip_ready", suspendWhenHidden = FALSE)

output$qp_export_result <- renderUI({
  r <- rv$resultado
  if (is.null(r)) return(NULL)
  producidos <- r$archivos[file.exists(r$archivos)]
  documentos <- length(unique(tools::file_path_sans_ext(basename(producidos))))
  pendientes <- nrow(r$errores)
  avisos <- length(r$avisos)
  completo <- pendientes == 0L && avisos == 0L && length(producidos) > 0L
  div(class = if (completo) "qp-export-feedback is-success" else "qp-export-feedback is-warning",
    div(class = "qp-export-feedback-line",
      icono_quipu(if (completo) "circle-check" else "triangle-alert"),
      tags$span(if (completo) {
        paste0(documentos, if (identical(modo_exportacion(), "imagen"))
          " certificates" else " documents", " generated successfully")
      } else {
        paste0(documentos, " documents generated; ", pendientes,
          " errors, ", avisos, " warnings")
      })),
    if (!is.null(r$zip) && file.exists(r$zip))
      div(class = "qp-export-file", icono_quipu("file-text"),
        tags$span(r$nombre_zip %||% "Quipu.zip")),
    if (pendientes || avisos) tags$details(class = "qp-export-errors",
      tags$summary("See generation details"),
      if (avisos) tags$ul(lapply(r$avisos, tags$li)),
      if (pendientes) tags$ul(lapply(seq_len(pendientes), function(i)
        tags$li(paste0("Row ", r$errores$fila[i], ": ", r$errores$mensaje[i])))))
  )
})

output$dl_zip <- downloadHandler(
  filename = function() {
    r <- rv$resultado
    if (is.null(r)) return(.qp_nombre_paquete("", modo_exportacion()))
    r$nombre_zip %||% .qp_nombre_paquete("", modo_exportacion())
  },
  content = function(file) {
    r <- rv$resultado
    if (is.null(r) || is.null(r$zip) || !file.exists(r$zip) ||
        !isTRUE(file.info(r$zip)$size > 0))
      stop("Generate the ZIP before downloading it.", call. = FALSE)
    if (!file.copy(r$zip, file, overwrite = TRUE))
      stop("Could not copy the generated ZIP.", call. = FALSE)
  }
)
