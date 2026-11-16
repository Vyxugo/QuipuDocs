# Controles de asignación de campos

interfaz_mapeo <- reactive({
  if (is.null(rv$plantilla)) return(p(class = "text-muted", "Choose a template."))
  cp <- campos()
  if (!length(cp)) return(p(class = "text-muted", "The template has no {{...}} fields yet."))
  cols <- names(rv$datos)
  ch <- opciones_col(cols)
  auto <- tryCatch(if (identical(rv$tipo, "imagen"))
    quipu:::.studio_sugerencias(cp, cols) else mapeo_automatico(cp, cols),
    error = function(e) list())
  tagList(lapply(cp, function(x) {
    tryCatch({
      prev <- isolate(input[[paste0("map_", x)]])
      h <- isolate(rv$heredar[[x]])
      sel <- if (identical(rv$tipo, "imagen"))
        quipu:::.studio_fuente_efectiva(x, isolate(rv$studio_sources), cols)
      else if (!is.null(prev) && prev %in% ch) prev
      else if (!is.null(h) && isTRUE(h$sel %in% ch)) h$sel
      else (auto[[x]] %||% MANUAL)
      if (!sel %in% unname(ch)) sel <- MANUAL
      man <- if (identical(rv$tipo, "imagen"))
        isolate(rv$studio_manuals[[x]]) %||% ""
      else isolate(input[[paste0("man_", x)]]) %||% h$man %||% ""
      fec <- isolate(input[[paste0("fec_", x)]]) %||% Sys.Date()
      largo <- x %in% c("cuerpo", "detalle", "asunto", "descripcion", "texto", "body", "detail", "subject", "description", "text")
      tip <- isolate(input[[paste0("render_", x)]]) %||%
        rv$render_import[[x]]$tipo %||% tipo_inicial_campo(x, sel, cols)
      encuadre <- isolate(input[[paste0("image_fit_", x)]]) %||%
        rv$render_import[[x]]$image_fit %||% "fit"
      borde_forma <- isolate(input[[paste0("image_border_", x)]]) %||%
        rv$render_import[[x]]$preserve_shape_border %||% FALSE
      ancho_foto <- isolate(input[[paste0("image_width_", x)]]) %||%
        rv$render_import[[x]]$image_width_cm %||% 5
      ubicacion <- ubicaciones_imagenes()[[x]] %||% "inline"
      en_forma <- "shape" %in% ubicacion
      fuera_forma <- "inline" %in% ubicacion
      div(class = "campo-fila",
        div(class = "campo-nombre", paste0("{{", x, "}}")),
        div(
          selectInput(paste0("map_", x), "Source", choices = ch,
                      selected = sel, width = "100%",
                      selectize = !identical(rv$tipo, "imagen")),
          if (identical(rv$tipo, "word")) tagList(
            selectInput(paste0("render_", x), "Render as",
              choices = c("Text" = "text", "QR code" = "qr",
                          "Image" = "image"),
              selected = tip, width = "100%"),
            conditionalPanel(sprintf("input.render_%s == 'image'", x),
              if (en_forma) tagList(
                selectInput(paste0("image_fit_", x), "Shape image framing",
                  choices = c("Fit (show entire picture)" = "fit",
                              "Fill (crop to shape)" = "fill"),
                  selected = encuadre, width = "100%"),
                checkboxInput(paste0("image_border_", x),
                  "Preserve shape border", value = isTRUE(borde_forma))),
              if (fuera_forma)
                numericInput(paste0("image_width_", x), "Image width outside shapes (cm)",
                  value = ancho_foto, min = 0.2, max = 100,
                  step = 0.5, width = "220px"))),
          conditionalPanel(sprintf("input.map_%s == '%s'", x, MANUAL),
            if (largo) textAreaInput(paste0("man_", x), NULL, value = man, rows = 2, width = "100%", placeholder = "Type the value...")
            else textInput(paste0("man_", x), NULL, value = man, width = "100%",
                           placeholder = "Type a value or URL...")),
          conditionalPanel(sprintf("input.map_%s == '%s'", x, FECHA),
            dateInput(paste0("fec_", x), NULL, value = fec, format = "dd/mm/yyyy", language = "en", width = "100%"))
        ))
    }, error = function(e)
      div(class = "campo-fila campo-error", div(class = "campo-nombre", paste0("{{", x, "}}")),
          p(class = "small text-danger mb-0", "This field could not be shown: ", conditionMessage(e))))
  }))
})
output$mapeo <- renderUI({
  if (!identical(rv$tipo, "word")) return(NULL)
  interfaz_mapeo()
})
output$studio_mapeo <- renderUI({
  if (!identical(rv$tipo, "imagen")) return(NULL)
  interfaz_mapeo()
})
# Mantener los controles activos aunque el panel esté contraído.
outputOptions(output, "studio_mapeo", suspendWhenHidden = FALSE)
