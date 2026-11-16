# Edición de campos de plantillas Word

refrescar_edicion <- function() {
  cp <- rv$campos_word
  updateSelectInput(session, "ed_campo", choices = cp)
  ps <- tryCatch(parrafos_docx(rv$plantilla), error = function(e) character())
  ps <- unique(trimws(ps[nzchar(trimws(ps)) & !grepl("{{", ps, fixed = TRUE)]))
  updateSelectizeInput(session, "ag_texto", choices = stats::setNames(ps, substr(ps, 1, 80)), selected = "")
}
editar_plantilla_actual <- function(...) {
  nuevo <- tempfile("plantilla_", fileext = ".docx")
  r <- tryCatch(editar_campos_docx(rv$plantilla, nuevo, ...), error = function(e) e)
  if (inherits(r, "error")) { aviso(conditionMessage(r)); return(NA_integer_) }
  registrar_temporal(r$salida)
  rv$plantilla <- r$salida
  rv$campos_word <- campos_plantilla(r$salida)
  refrescar_edicion()
  r$cambios
}
observeEvent(input$ed_renombrar, {
  S(rv$plantilla, identical(rv$tipo, "word"))
  viejo <- input$ed_campo %||% ""; nuevo <- normalizar_nombre(input$ed_nuevo %||% "")
  if (!nzchar(viejo)) return(aviso("Choose the field you want to rename."))
  if (!nzchar(nuevo)) return(aviso("Type the new name of the field."))
  if (nuevo %in% rv$campos_word) return(aviso("There is already a field with that name."))
  rv$heredar <- stats::setNames(list(list(sel = input[[paste0("map_", viejo)]], man = input[[paste0("man_", viejo)]])), nuevo)
  rv$render_import[[nuevo]] <- list(tipo = input[[paste0("render_", viejo)]] %||%
    tipo_inicial_campo(viejo, input[[paste0("map_", viejo)]]),
    fuente = input[[paste0("map_", viejo)]])
  if (!is.na(editar_plantilla_actual(renombrar = stats::setNames(nuevo, viejo)))) updateTextInput(session, "ed_nuevo", value = "")
})
observeEvent(input$ed_quitar, {
  S(rv$plantilla, identical(rv$tipo, "word"))
  viejo <- input$ed_campo %||% ""
  if (!nzchar(viejo)) return(aviso("Choose the field you want to remove."))
  editar_plantilla_actual(quitar = viejo)
})
observeEvent(input$ag_agregar, {
  S(rv$plantilla, identical(rv$tipo, "word"))
  txt <- input$ag_texto %||% ""; campo <- input$ag_campo %||% ""
  if (!nzchar(txt)) return(aviso("Choose or type the Word text that will become the field."))
  if (!nzchar(normalizar_nombre(campo))) return(aviso("Type the name of the new field."))
  n <- editar_plantilla_actual(agregar = list(buscar = txt, campo = campo))
  if (isTRUE(n == 0)) aviso("That text was not found in the Word file (copy it exactly, from a single paragraph).", "warning")
  else if (!is.na(n)) { updateTextInput(session, "ag_campo", value = ""); aviso(paste0("Done: ", n, " change(s)."), "message") }
})
observeEvent(input$ed_restaurar, {
  S(rv$plantilla_orig, identical(rv$tipo, "word"))
  rv$plantilla <- rv$plantilla_orig
  rv$campos_word <- campos_plantilla(rv$plantilla)
  refrescar_edicion()
})
output$dl_plantilla <- downloadHandler(
  filename = function() "edited_template.docx",
  content = function(file) { S(rv$plantilla); file.copy(rv$plantilla, file) })
