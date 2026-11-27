# Certificate object operations

# Browser object actions carry immutable IDs and share the edit revision queue.
observeEvent(input$studio_object_action, {
  action <- input$studio_object_action
  if (!identical(rv$tipo, "imagen") || !is.list(action) ||
      !is.character(action$id) || length(action$id) != 1L ||
      !is.character(action$kind) || length(action$kind) != 1L ||
      is.null(action$nonce)) return()
  id <- action$id
  nonce <- action$nonce
  if (replay_studio_ack(id, nonce)) return()
  accepted <- FALSE
  state <- NULL
  created <- NULL
  on.exit(send_studio_ack("quipu_studio_model_ack",
    list(id = id, nonce = nonce,
      accepted = accepted, state = state, created = created,
      removed = accepted && identical(action$kind, "delete"))), add = TRUE)

  if (identical(action$kind, "create")) {
    if (!QuipuDocs:::.is_valid_design_element_id(id) ||
        !is.null(QuipuDocs:::.find_design_element_index(rv$elementos, id)) ||
        !is.character(action$type) || length(action$type) != 1L ||
        !action$type %in% c("text", "qr", "image")) return()
    element <- switch(action$type,
      text = new_certificate_element(t("ui.certificate.new_text"), 50, 50, 24, id = id),
      qr = new_certificate_element("{{enlace}}", 85, 80, 110, type = "qr", id = id),
      image = new_certificate_element("{{imagen}}", 75, 50,
        type = "image", image_width = 20, image_height = 25, id = id))
    rv$elementos <- c(rv$elementos, list(element))
    rv$selected_element_id <- id
    state <- element
    accepted <- TRUE
    return()
  }

  if (identical(action$kind, "restore")) {
    if (!is.null(QuipuDocs:::.find_design_element_index(rv$elementos, id)) ||
        !is.list(action$element)) return()
    element <- tryCatch(QuipuDocs:::.parse_design_element(action$element),
      error = function(error) NULL)
    if (is.null(element) || !identical(element$id, id) ||
        !QuipuDocs:::.design_scalar_number(action$base_revision, 0, 2147483645) ||
        !QuipuDocs:::.design_scalar_number(action$index, 0, length(rv$elementos)) ||
        action$index != floor(action$index))
      return()
    element$revision <- as.integer(action$base_revision) + 1L
    rv$elementos <- append(rv$elementos, list(element), after = as.integer(action$index))
    rv$selected_element_id <- id
    state <- element
    accepted <- TRUE
    return()
  }

  index <- QuipuDocs:::.find_design_element_index(rv$elementos, id)
  if (is.null(index)) return()
  original <- rv$elementos[[index]]
  state <- original
  if (!QuipuDocs:::.design_scalar_number(action$base_revision, 0, 2147483646) ||
      action$base_revision != original$revision) return()

  if (identical(action$kind, "duplicate")) {
    new_id <- action$new_id
    if (!QuipuDocs:::.is_valid_design_element_id(new_id) ||
        !is.null(QuipuDocs:::.find_design_element_index(rv$elementos, new_id))) return()
    updated <- QuipuDocs:::.duplicate_design_element(rv$elementos, id, new_id)
    rv$elementos <- updated
    created <- updated[[index + 1L]]
    rv$selected_element_id <- new_id
    accepted <- TRUE
  } else if (identical(action$kind, "delete")) {
    rv$elementos <- QuipuDocs:::.remove_design_element(rv$elementos, id)
    rv$selected_element_id <- if (length(rv$elementos))
      rv$elementos[[min(index, length(rv$elementos))]]$id else NULL
    # The removed object has no authoritative state, but the coordinator
    # still needs a final revision to acknowledge the deletion.
    state <- list(id = id, revision = original$revision + 1L)
    accepted <- TRUE
  }
})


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
    nuevos <- QuipuDocs:::.duplicate_design_element(rv$elementos, rv$selected_element_id)
    rv$selected_element_id <- nuevos[[i + 1L]]$id
    rv$elementos <- nuevos
  })
  observeEvent(input$el_del, {
    i <- selected_element_index(); S(i)
    nuevos <- QuipuDocs:::.remove_design_element(rv$elementos, rv$selected_element_id)
    rv$selected_element_id <- if (length(nuevos)) nuevos[[min(i, length(nuevos))]]$id else NULL
    rv$elementos <- nuevos
  })
  observeEvent(input$el_insertar, {
    i <- selected_element_index(); S(i, input$el_campo)
    marcador <- paste0("{{", input$el_campo, "}}")
    # Image and QR use a single field; Text may deliberately combine fields.
    contenido <- if (identical(rv$elementos[[i]]$type, "text"))
      paste0(rv$elementos[[i]]$text, marcador) else marcador
    rv$elementos <- QuipuDocs:::.update_design_element(rv$elementos,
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
    content = function(file) {
      snapshot <- isolate(studio_export_snapshot())
      design <- if (identical(snapshot$purpose, "design"))
        snapshot$elements else rv$elementos
      template <- if (identical(snapshot$purpose, "design"))
        snapshot$template else rv$plantilla
      save_design(design, file, basename(template %||% ""))
    })
