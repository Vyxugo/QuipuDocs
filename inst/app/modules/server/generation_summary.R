# Generation summary


document_count <- reactive({
  S(rv$plantilla)
  nrow(mapped_data())
})
output$resumen_gen <- renderUI({
  if (is.null(rv$plantilla)) return(NULL)
  count <- document_count()
  note <- if (identical(rv$tipo, "imagen") && !is.null(rv$datos) &&
              nrow(rv$datos) > 1L && count == 1L)
    paste0(" ", t("ui.generation.unmapped")) else ""
  text <- if (isTRUE(input$prueba) && count > 1L)
    t("ui.generation.test_mode", count)
  else t("ui.generation.count", count)
  p(class = "small", paste0(text, note))
})
