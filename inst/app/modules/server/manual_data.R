# Manual table editor

create_manual_table <- function(cols) {
  cols <- trimws(cols); cols <- cols[!is.na(cols) & nzchar(cols)]
  if (!length(cols)) cols <- "name"
  normalized <- normalize_field_name(cols)
  if (anyNA(normalized) || any(!nzchar(normalized)) || anyDuplicated(normalized)) {
    QuipuDocs::abort_quipu("errors.shiny_invalid_manual_columns")
  }
  d <- as.data.frame(matrix("", 1L, length(cols)), stringsAsFactors = FALSE)
  names(d) <- normalized
  d
}
update_manual_table <- function(d) { rv$manual <- d; rv$man_ver <- rv$man_ver + 1 }
observeEvent(input$man_crear, update_manual_table(create_manual_table(strsplit(input$man_cols %||% "", ",")[[1]])))
observeEvent(input$man_campos, { S(rv$plantilla); update_manual_table(create_manual_table(template_fields())) })
observeEvent(input$man_fila_add, {
  d <- rv$manual
  if (is.null(d)) d <- create_manual_table(strsplit(input$man_cols %||% "", ",")[[1]])
  d[nrow(d) + 1, ] <- ""
  update_manual_table(d)
})
observeEvent(input$man_fila_del, {
  d <- rv$manual; S(!is.null(d))
  sel <- input$tabla_manual_rows_selected
  sel <- intersect(as.integer(sel), seq_len(nrow(d)))
  if (length(sel)) d <- d[-sel, , drop = FALSE]
  if (!nrow(d)) d[1, ] <- ""
  rownames(d) <- NULL
  update_manual_table(d)
})
output$tabla_manual <- DT::renderDT({
  rv$man_ver
  d <- isolate(rv$manual)
  if (is.null(d)) d <- create_manual_table(strsplit(isolate(input$man_cols) %||% "", ",")[[1]])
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
