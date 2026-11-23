# Word template field editor

refresh_field_editor <- function() {
  cp <- rv$campos_word
  updateSelectInput(session, "ed_campo", choices = cp)
  ps <- tryCatch(extract_docx_paragraphs(rv$plantilla), error = function(e) character())
  ps <- unique(trimws(ps[nzchar(trimws(ps)) & !grepl("{{", ps, fixed = TRUE)]))
  updateSelectizeInput(session, "ag_texto", choices = stats::setNames(ps, substr(ps, 1, 80)), selected = "")
}
edit_current_template <- function(...) {
  nuevo <- tempfile("plantilla_", fileext = ".docx")
  r <- tryCatch(edit_docx_fields(rv$plantilla, nuevo, ...), error = function(e) e)
  if (inherits(r, "error")) { notify_user(r); return(NA_integer_) }
  register_temporary_file(r$output)
  rv$plantilla <- r$output
  rv$campos_word <- get_template_fields(r$output)
  refresh_field_editor()
  r$changes
}
observeEvent(input$ed_renombrar, {
  S(rv$plantilla, identical(rv$tipo, "word"))
  viejo <- input$ed_campo %||% ""; nuevo <- normalize_field_name(input$ed_nuevo %||% "")
  if (!nzchar(viejo)) return(notify_user(t("ui.template.choose_rename")))
  if (!nzchar(nuevo)) return(notify_user(t("ui.template.new_name")))
  if (nuevo %in% rv$campos_word) return(notify_user(t("ui.template.duplicate")))
  rv$heredar <- stats::setNames(list(list(sel = input[[paste0("map_", viejo)]], man = input[[paste0("man_", viejo)]])), nuevo)
  rv$render_import[[nuevo]] <- list(type = input[[paste0("render_", viejo)]] %||%
    initial_field_type(viejo, input[[paste0("map_", viejo)]]),
    source = input[[paste0("map_", viejo)]])
  if (!is.na(edit_current_template(rename = stats::setNames(nuevo, viejo)))) updateTextInput(session, "ed_nuevo", value = "")
})
observeEvent(input$ed_quitar, {
  S(rv$plantilla, identical(rv$tipo, "word"))
  viejo <- input$ed_campo %||% ""
  if (!nzchar(viejo)) return(notify_user(t("ui.template.choose_remove")))
  edit_current_template(remove = viejo)
})
observeEvent(input$ag_agregar, {
  S(rv$plantilla, identical(rv$tipo, "word"))
  txt <- input$ag_texto %||% ""; campo <- input$ag_campo %||% ""
  if (!nzchar(txt)) return(notify_user(t("ui.template.choose_text")))
  if (!nzchar(normalize_field_name(campo))) return(notify_user(t("ui.template.enter_field")))
  n <- edit_current_template(add = list(search = txt, field = campo))
  if (isTRUE(n == 0)) notify_user(t("ui.template.not_found"), "warning")
  else if (!is.na(n)) { updateTextInput(session, "ag_campo", value = ""); notify_user(t("ui.template.updated", n), "message") }
})
observeEvent(input$ed_restaurar, {
  S(rv$plantilla_orig, identical(rv$tipo, "word"))
  rv$plantilla <- rv$plantilla_orig
  rv$campos_word <- get_template_fields(rv$plantilla)
  refresh_field_editor()
})
output$dl_plantilla <- downloadHandler(
  filename = function() "edited_template.docx",
  content = function(file) { S(rv$plantilla); file.copy(rv$plantilla, file) })
