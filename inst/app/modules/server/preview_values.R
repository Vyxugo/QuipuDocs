# Preview row and field values

selected_row <- reactive({
    n <- if (is.null(rv$datos)) 1 else nrow(rv$datos)
    row <- if (identical(rv$tipo, "word")) input$fila_prev_word else input$fila_prev
    max(1, min(n, row %||% 1))
  })
  base_preview_values <- reactive({
    S(rv$plantilla)
    f <- selected_row()
    v <- tryCatch(row_values(mapped_data(if (is.null(rv$datos)) NULL else f), 1,
      language = current_language()), error = function(e) {
      notify_user(t("ui.preview.values_failed"), "warning"); list()
    })
    v$n <- as.character(f)
    v
  })
  preview_values <- reactive(base_preview_values())

  # An empty manually entered field is unassigned. A mapped, empty DATA CELL
  # is different: it remains assigned and renders as an empty/missing value.
  unassigned_preview_fields <- reactive({
    mm <- field_mapping()
    if (identical(rv$tipo, "imagen")) {
      for (id in names(studio_media_sources())) {
        source <- studio_media_sources()[[id]]
        if (!source %in% names(rv$datos))
          mm[[QuipuDocs:::.studio_media_field_name(id)]] <-
            list(origin = "manual", value = "")
      }
    }
    names(mm)[vapply(mm, function(m) {
      identical(m$origin, "manual") &&
        !nzchar(trimws(as.character(m$value %||% "")))
    }, logical(1))]
  })
