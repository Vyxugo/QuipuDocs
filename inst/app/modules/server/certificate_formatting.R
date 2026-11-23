# Certificate object formatting and inline text

observeEvent(input$studio_format_action, {
  a <- input$studio_format_action
  if (!identical(rv$tipo, "imagen") || !is.list(a) ||
      !is.character(a$id) || length(a$id) != 1L) return()
  i <- quipu:::.find_design_element_index(rv$elementos, a$id)
  accepted <- FALSE
  state <- if (!is.null(i)) rv$elementos[[i]] else NULL
  nonce <- a$nonce
  on.exit(session$onFlushed(function() session$sendCustomMessage(
    "quipu_studio_model_ack", list(id = a$id, nonce = nonce,
      accepted = accepted, state = state)), once = TRUE), add = TRUE)
  if (is.null(i)) return()
  change <- quipu:::.studio_safe_formatting(rv$elementos[[i]], a$field, a$value)
  if (is.null(change)) return()
  updated <- tryCatch(quipu:::.update_design_element(
    rv$elementos, a$id, change, expected_revision = a$base_revision),
    error = function(error) error)
  if (inherits(updated, "error")) return()
  if (!identical(rv$elementos, updated)) rv$elementos <- updated
  state <- updated[[i]]
  accepted <- TRUE
})

# Inline editing is restricted to completely manual text. Mixed/dynamic
# objects remain editable through Properties, never through the rendered row.
observeEvent(input$studio_text_action, {
  a <- input$studio_text_action
  if (!identical(rv$tipo, "imagen") || !is.list(a) ||
      !is.character(a$id) || length(a$id) != 1L) return()
  id <- a$id
  nonce <- a$nonce
  i <- quipu:::.find_design_element_index(rv$elementos, id)
  previous <- if (is.null(i)) NULL else rv$elementos[[i]]
  validated <- quipu:::.studio_update_plain_text(previous, a$text)
  accepted <- !is.null(validated)
  if (accepted) {
    updated <- tryCatch(quipu:::.update_design_element(
      rv$elementos, id, list(text = validated)), error = function(e) e)
    accepted <- !inherits(updated, "error")
    if (accepted) {
      if (!identical(rv$elementos, updated)) rv$elementos <- updated
      if (identical(rv$selected_element_id, id)) {
        freezeReactiveValue(input, "el_texto")
        updateTextAreaInput(session, "el_texto", value = validated)
      }
    }
  }
  # Return the authoritative revision so the browser cannot reinstate
  # text or coordinates from an older preview snapshot.
  result <- list(id = id, nonce = nonce, accepted = accepted,
    text = if (accepted) validated else previous$text %||% "",
    state = if (accepted) updated[[i]] else previous)
  session$onFlushed(function()
    session$sendCustomMessage("quipu_studio_text_ack", result), once = TRUE)
})
