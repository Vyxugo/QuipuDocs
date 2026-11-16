# Datos y valores de previsualización

  fila_sel <- reactive({
    n <- if (is.null(rv$datos)) 1 else nrow(rv$datos)
    row <- if (identical(rv$tipo, "word")) input$fila_prev_word else input$fila_prev
    max(1, min(n, row %||% 1))
  })
  valores_base <- reactive({
    S(rv$plantilla)
    f <- fila_sel()
    v <- tryCatch(valores_fila(datos_map(if (is.null(rv$datos)) NULL else f), 1), error = function(e) {
      aviso(paste("Some values could not be read:", conditionMessage(e)), "warning"); list()
    })
    v$n <- as.character(f)
    v
  })
  valores_vista <- reactive(valores_base())

  # An empty manually entered field is unassigned. A mapped, empty DATA CELL
  # is different: it remains assigned and renders as an empty/missing value.
  campos_preview_libres <- reactive({
    mm <- mapeo()
    names(mm)[vapply(mm, function(m) {
      identical(m$origen, "manual") &&
        !nzchar(trimws(as.character(m$valor %||% "")))
    }, logical(1))]
  })
