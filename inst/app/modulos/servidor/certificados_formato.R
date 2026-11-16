# Edición del texto y formato de los certificados

# Contextual toolbar edits only the selected text object by immutable ID.
# Never use stale Shiny controls to overwrite a newer toolbar action.
observeEvent(input$studio_format_action, {
  a <- input$studio_format_action
  if (!identical(rv$tipo, "imagen") || !is.list(a) ||
      !is.character(a$id) || length(a$id) != 1L) return()
  i <- quipu:::.indice_elemento_diseno(rv$elementos, a$id)
  if (is.null(i)) return()
  change <- quipu:::.studio_formato_seguro(rv$elementos[[i]], a$field, a$value)
  if (is.null(change)) return()
  updated <- tryCatch(quipu:::.actualizar_elemento_diseno(
    rv$elementos, a$id, change), error = function(e) e)
  if (inherits(updated, "error")) { aviso(conditionMessage(updated)); return() }
  if (!identical(rv$elementos, updated)) rv$elementos <- updated
})

# Inline editing is restricted to completely manual text. Mixed/dynamic
# objects remain editable through Properties, never through the rendered row.
observeEvent(input$studio_text_action, {
  a <- input$studio_text_action
  if (!identical(rv$tipo, "imagen") || !is.list(a) ||
      !is.character(a$id) || length(a$id) != 1L) return()
  id <- a$id
  nonce <- a$nonce
  i <- quipu:::.indice_elemento_diseno(rv$elementos, id)
  previous <- if (is.null(i)) NULL else rv$elementos[[i]]
  validated <- quipu:::.studio_texto_directo(previous, a$text)
  accepted <- !is.null(validated)
  if (accepted) {
    updated <- tryCatch(quipu:::.actualizar_elemento_diseno(
      rv$elementos, id, list(texto = validated)), error = function(e) e)
    accepted <- !inherits(updated, "error")
    if (accepted) {
      if (!identical(rv$elementos, updated)) rv$elementos <- updated
      if (identical(rv$selected_element_id, id)) {
        freezeReactiveValue(input, "el_texto")
        updateTextAreaInput(session, "el_texto", value = validated)
      }
    }
  }
  # Capture values before the flush callback: no reactive reads there.
  result <- list(id = id, nonce = nonce, accepted = accepted,
    text = if (accepted) validated else previous$texto %||% "")
  session$onFlushed(function()
    session$sendCustomMessage("chasqui_studio_text_ack", result), once = TRUE)
})
