# Resumen de la generación de documentos

  cantidad_documentos <- reactive({ S(rv$plantilla); nrow(datos_map()) })
  output$resumen_gen <- renderUI({
    if (is.null(rv$plantilla)) return(NULL)
    n <- cantidad_documentos()
    note <- if (identical(rv$tipo, "imagen") && !is.null(rv$datos) &&
        nrow(rv$datos) > 1L && n == 1L)
      " No spreadsheet column is currently mapped; only one document will be generated."
    else ""
    p(class = "small", paste0(
      if (isTRUE(input$prueba) && n > 1) paste0("Test mode: 1 document will be created (the table has ", n, ".")
      else paste0("Documents to create: ", n, "."), note))
  })

