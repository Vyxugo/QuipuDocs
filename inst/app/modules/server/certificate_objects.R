# Certificate object operations

add_certificate_element <- function(elemento) {
    rv$selected_element_id <- elemento$id
    rv$elementos <- c(rv$elementos, list(elemento))
  }
  observeEvent(input$el_add, {
    add_certificate_element(new_certificate_element(t("ui.certificate.new_text"), 50, 50, 24))
  })
  observeEvent(input$el_add_qr, {
    add_certificate_element(new_certificate_element("{{enlace}}", 85, 80, 110, type = "qr"))
  })
  observeEvent(input$el_add_image, {
    add_certificate_element(new_certificate_element("{{imagen}}", 75, 50,
      type = "image", image_width = 20, image_height = 25))
  })
  observeEvent(input$el_duplicate, {
    i <- selected_element_index(); S(i)
    nuevos <- quipu:::.duplicate_design_element(rv$elementos, rv$selected_element_id)
    rv$selected_element_id <- nuevos[[i + 1L]]$id
    rv$elementos <- nuevos
  })
  observeEvent(input$el_del, {
    i <- selected_element_index(); S(i)
    nuevos <- quipu:::.remove_design_element(rv$elementos, rv$selected_element_id)
    rv$selected_element_id <- if (length(nuevos)) nuevos[[min(i, length(nuevos))]]$id else NULL
    rv$elementos <- nuevos
  })
  observeEvent(input$el_insertar, {
    i <- selected_element_index(); S(i, input$el_campo)
    marcador <- paste0("{{", input$el_campo, "}}")
    # Image and QR use a single field; Text may deliberately combine fields.
    contenido <- if (identical(rv$elementos[[i]]$type, "text"))
      paste0(rv$elementos[[i]]$text, marcador) else marcador
    rv$elementos <- quipu:::.update_design_element(rv$elementos,
      rv$selected_element_id, list(text = contenido))
    freezeReactiveValue(input, "el_texto")
    updateTextAreaInput(session, "el_texto", value = contenido)
  })
  observeEvent(input$up_diseno, {
    r <- tryCatch({
      nuevos <- read_design(input$up_diseno$datapath)
      rv$selected_element_id <- NULL
      rv$elementos <- nuevos
      NULL
    }, error = function(e) conditionMessage(e))
    if (!is.null(r)) notify_user(t("ui.certificate.design_read_failed"))
  })
  output$dl_diseno <- downloadHandler(
    filename = function() "quipu_design.json",
    content = function(file) save_design(rv$elementos, file, basename(rv$plantilla %||% "")))
