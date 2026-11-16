# Interpretación del mapeo y las opciones de imagen

# Actualizar el tipo sugerido solo cuando cambia la fuente del campo.
observe({
  if (!identical(rv$tipo, "word") || is.null(rv$plantilla)) return()
  cp <- campos()
  for (x in cp) {
    sel <- input[[paste0("map_", x)]]
    if (is.null(sel) || identical(rv$fuente_render[[x]], sel)) next
    rv$fuente_render[[x]] <- sel
    importado <- rv$render_import[[x]]
    tip <- if (!is.null(importado) && identical(importado$fuente, sel))
      importado$tipo else tipo_inicial_campo(x, sel)
    updateSelectInput(session, paste0("render_", x), selected = tip)
  }
})

image_options_campos <- reactive({
  cp <- names(render_as_campos())[render_as_campos() == "image"]
  stats::setNames(lapply(cp, function(x) {
    ubicacion <- ubicaciones_imagenes()[[x]] %||% "inline"
    op <- list()
    if ("shape" %in% ubicacion) {
      op$fit <- input[[paste0("image_fit_", x)]] %||%
        rv$render_import[[x]]$image_fit %||% "fit"
      op$preserve_shape_border <- isTRUE(input[[paste0("image_border_", x)]] %||%
        rv$render_import[[x]]$preserve_shape_border %||% FALSE)
    }
    if ("inline" %in% ubicacion)
      op$width_cm <- input[[paste0("image_width_", x)]] %||%
        rv$render_import[[x]]$image_width_cm %||% 5
    op
  }), cp)
})

mapeo <- reactive({
  cp <- campos()
  stats::setNames(lapply(cp, function(x) {
    o <- if (identical(rv$tipo, "imagen"))
      quipu:::.studio_fuente_efectiva(x, rv$studio_sources, names(rv$datos))
    else input[[paste0("map_", x)]] %||% MANUAL
    m <- if (identical(o, MANUAL)) list(origen = "manual",
      valor = if (identical(rv$tipo, "imagen"))
        rv$studio_manuals[[x]] %||% ""
      else input[[paste0("man_", x)]] %||% "")
    else if (identical(o, HOY)) list(origen = "hoy", valor = "")
    else if (identical(o, FECHA)) list(origen = "manual", valor = fecha_es(input[[paste0("fec_", x)]] %||% Sys.Date()))
    else list(origen = "columna", valor = o)
    if (identical(rv$tipo, "word")) {
      m$render_as <- input[[paste0("render_", x)]] %||%
        tipo_inicial_campo(x, o)
      if (identical(m$render_as, "image")) {
        ubi <- ubicaciones_imagenes()[[x]] %||% "inline"
        if ("shape" %in% ubi) {
          m$image_fit <- input[[paste0("image_fit_", x)]] %||% "fit"
          m$preserve_shape_border <- isTRUE(input[[paste0("image_border_", x)]])
        }
        if ("inline" %in% ubi)
          m$image_width_cm <- input[[paste0("image_width_", x)]] %||% 5
      }
    }
    m
  }), cp)
})
