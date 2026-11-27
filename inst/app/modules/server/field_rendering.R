# Choose field rendering types and image contexts

initial_field_type <- function(campo, fuente, cols = names(rv$datos)) {
    # Preserve legacy qr_* templates as the initial choice, without forcing it.
    if (is_qr_field_name(campo)) return("qr")
    if (!is.null(fuente) && length(fuente) == 1L && fuente %in% cols &&
        !is.null(rv$datos)) {
      imagenes <- attr(rv$datos, "quipu_embedded_images")
      if (is.data.frame(imagenes) && nrow(imagenes) &&
          any(imagenes$column == match(fuente, names(rv$datos)) &
              imagenes$status == "available")) return("image")
      contenido <- QuipuDocs:::.detect_column_content(rv$datos[[fuente]])
      return(QuipuDocs:::infer_render_type(contenido))
    }
    if (identical(fuente, SOURCE_MANUAL)) {
      valor <- input[[paste0("man_", campo)]] %||% ""
      return(QuipuDocs:::infer_render_type(QuipuDocs:::.detect_column_content(valor)))
    }
    "text"
  }
  field_render_types <- reactive({
    cp <- if (identical(rv$tipo, "word")) template_fields() else character()
    stats::setNames(vapply(cp, function(x) {
      elegido <- input[[paste0("render_", x)]]
      if (is.null(elegido)) {
        fuente <- input[[paste0("map_", x)]] %||% SOURCE_MANUAL
        elegido <- rv$render_import[[x]]$type %||% initial_field_type(x, fuente)
      }
      QuipuDocs:::normalize_render_type(elegido)
    }, character(1L)), cp)
  })
  # Inspect marker context once per template, not for every image request.
  image_field_locations <- reactive({
    if (!identical(rv$tipo, "word") || is.null(rv$plantilla)) return(list())
    tryCatch(QuipuDocs:::.find_word_field_locations(rv$plantilla),
             error = function(e) list())
  })
