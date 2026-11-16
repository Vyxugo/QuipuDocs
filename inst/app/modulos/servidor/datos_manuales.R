# Edición de tablas manuales

crear_tabla_manual <- function(cols) {
  cols <- trimws(cols); cols <- cols[nzchar(cols)]
  if (!length(cols)) cols <- "name"
  d <- as.data.frame(matrix("", 1, length(cols)), stringsAsFactors = FALSE)
  names(d) <- cols
  d
}
actualizar_tabla_manual <- function(d) { rv$manual <- d; rv$man_ver <- rv$man_ver + 1 }
observeEvent(input$man_crear, actualizar_tabla_manual(crear_tabla_manual(strsplit(input$man_cols %||% "", ",")[[1]])))
observeEvent(input$man_campos, { S(rv$plantilla); actualizar_tabla_manual(crear_tabla_manual(campos())) })
observeEvent(input$man_fila_add, {
  d <- rv$manual
  if (is.null(d)) d <- crear_tabla_manual(strsplit(input$man_cols %||% "", ",")[[1]])
  d[nrow(d) + 1, ] <- ""
  actualizar_tabla_manual(d)
})
observeEvent(input$man_fila_del, {
  d <- rv$manual; S(!is.null(d))
  sel <- input$tabla_manual_rows_selected
  if (length(sel)) d <- d[-sel, , drop = FALSE]
  if (!nrow(d)) d[1, ] <- ""
  rownames(d) <- NULL
  actualizar_tabla_manual(d)
})
output$tabla_manual <- DT::renderDT({
  rv$man_ver
  d <- isolate(rv$manual)
  if (is.null(d)) d <- crear_tabla_manual(strsplit(isolate(input$man_cols) %||% "", ",")[[1]])
  DT::datatable(d, rownames = FALSE, editable = list(target = "cell"), selection = "multiple",
    options = list(pageLength = 10, scrollX = TRUE, scrollY = "54vh",
      scrollCollapse = TRUE, dom = "tp"))
})
observeEvent(input$tabla_manual_cell_edit, {
  S(rv$manual)
  rv$manual <- DT::editData(rv$manual, input$tabla_manual_cell_edit, rownames = FALSE)
  if (identical(input$origen, "manual")) rv$datos <- rv$manual
})
observeEvent(rv$man_ver, { if (identical(input$origen, "manual") && !is.null(rv$manual)) rv$datos <- rv$manual }, ignoreInit = TRUE)
