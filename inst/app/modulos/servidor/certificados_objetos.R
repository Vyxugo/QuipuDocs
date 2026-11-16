# Acciones de los objetos del certificado

  agregar_elemento_certificado <- function(elemento) {
    rv$selected_element_id <- elemento$id
    rv$elementos <- c(rv$elementos, list(elemento))
  }
  observeEvent(input$el_add, {
    agregar_elemento_certificado(diseno_imagen("New text", 50, 50, 24))
  })
  observeEvent(input$el_add_qr, {
    agregar_elemento_certificado(diseno_imagen("{{enlace}}", 85, 80, 110, tipo = "qr"))
  })
  observeEvent(input$el_add_image, {
    agregar_elemento_certificado(diseno_imagen("{{imagen}}", 75, 50,
      tipo = "imagen", image_width = 20, image_height = 25))
  })
  observeEvent(input$el_duplicate, {
    i <- elegido(); S(i)
    nuevos <- quipu:::.duplicar_elemento_diseno(rv$elementos, rv$selected_element_id)
    rv$selected_element_id <- nuevos[[i + 1L]]$id
    rv$elementos <- nuevos
  })
  observeEvent(input$el_del, {
    i <- elegido(); S(i)
    nuevos <- quipu:::.eliminar_elemento_diseno(rv$elementos, rv$selected_element_id)
    rv$selected_element_id <- if (length(nuevos)) nuevos[[min(i, length(nuevos))]]$id else NULL
    rv$elementos <- nuevos
  })
  observeEvent(input$el_insertar, {
    i <- elegido(); S(i, input$el_campo)
    marcador <- paste0("{{", input$el_campo, "}}")
    # Image and QR use a single field; Text may deliberately combine fields.
    contenido <- if (identical(rv$elementos[[i]]$tipo, "texto"))
      paste0(rv$elementos[[i]]$texto, marcador) else marcador
    updateTextAreaInput(session, "el_texto", value = contenido)
  })
  observeEvent(input$up_diseno, {
    r <- tryCatch({
      nuevos <- leer_diseno(input$up_diseno$datapath)
      rv$selected_element_id <- NULL
      rv$elementos <- nuevos
      NULL
    }, error = function(e) conditionMessage(e))
    if (!is.null(r)) aviso(paste("Could not read the design:", r))
  })
  output$dl_diseno <- downloadHandler(
    filename = function() "quipu_design.json",
    content = function(file) guardar_diseno(rv$elementos, file, basename(rv$plantilla %||% "")))
