# Preparación de tipos de campo y opciones de imagen

  tipo_inicial_campo <- function(campo, fuente, cols = names(rv$datos)) {
    # Preserve legacy qr_* templates as the initial choice, without forcing it.
    if (es_qr(campo)) return("qr")
    if (!is.null(fuente) && length(fuente) == 1L && fuente %in% cols &&
        !is.null(rv$datos)) {
      imagenes <- attr(rv$datos, "chasqui_embedded_images")
      if (is.data.frame(imagenes) && nrow(imagenes) &&
          any(imagenes$column == match(fuente, names(rv$datos)) &
              imagenes$status == "available")) return("image")
      contenido <- quipu:::.detectar_contenido_columna(rv$datos[[fuente]])
      return(quipu:::render_as_inicial(contenido))
    }
    if (identical(fuente, MANUAL)) {
      valor <- input[[paste0("man_", campo)]] %||% ""
      return(quipu:::render_as_inicial(quipu:::.detectar_contenido_columna(valor)))
    }
    "text"
  }
  render_as_campos <- reactive({
    cp <- if (identical(rv$tipo, "word")) campos() else character()
    stats::setNames(vapply(cp, function(x) {
      elegido <- input[[paste0("render_", x)]]
      if (is.null(elegido)) {
        fuente <- input[[paste0("map_", x)]] %||% MANUAL
        elegido <- rv$render_import[[x]]$tipo %||% tipo_inicial_campo(x, fuente)
      }
      quipu:::normalizar_render_as(elegido)
    }, character(1L)), cp)
  })
  # Inspect marker context once per template, not for every image request.
  ubicaciones_imagenes <- reactive({
    if (!identical(rv$tipo, "word") || is.null(rv$plantilla)) return(list())
    tryCatch(quipu:::.ubicaciones_campos_word(rv$plantilla),
             error = function(e) list())
  })
