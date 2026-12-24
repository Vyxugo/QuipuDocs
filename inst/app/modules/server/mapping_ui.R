# Field mapping controls

mapping_controls <- reactive({
  if (is.null(rv$plantilla)) return(p(class = "text-muted", t("ui.mapping.choose_template")))
  cp <- template_fields()
  if (!length(cp)) return(p(class = "text-muted", t("ui.mapping.no_fields")))
  cols <- names(rv$datos)
  ch <- column_choices(cols)
  auto <- tryCatch(if (identical(rv$tipo, "imagen"))
    QuipuDocs:::.studio_suggest_sources(cp, cols) else auto_map_fields(cp, cols),
    error = function(e) list())
  tagList(lapply(cp, function(x) {
    tryCatch({
      prev <- isolate(input[[paste0("map_", x)]])
      h <- isolate(rv$heredar[[x]])
      sel <- if (identical(rv$tipo, "imagen"))
        QuipuDocs:::.studio_effective_source(x, isolate(rv$studio_sources), cols)
      # A manual field left empty takes its column once the data are loaded.
      else if (!is.null(prev) && prev %in% ch &&
               !(identical(prev, SOURCE_MANUAL) &&
                   !nzchar(isolate(input[[paste0("man_", x)]]) %||% ""))) prev
      else if (!is.null(h) && isTRUE(h$sel %in% ch)) h$sel
      else (auto[[x]] %||% SOURCE_MANUAL)
      if (!sel %in% unname(ch)) sel <- SOURCE_MANUAL
      man <- if (identical(rv$tipo, "imagen"))
        isolate(rv$studio_manuals[[x]]) %||% ""
      else isolate(input[[paste0("man_", x)]]) %||% h$man %||% ""
      fec <- isolate(input[[paste0("fec_", x)]]) %||% Sys.Date()
      largo <- x %in% c("cuerpo", "detalle", "asunto", "descripcion", "texto", "body", "detail", "subject", "description", "text")
      tip <- isolate(input[[paste0("render_", x)]]) %||%
        rv$render_import[[x]]$type %||% initial_field_type(x, sel, cols)
      encuadre <- isolate(input[[paste0("image_fit_", x)]]) %||%
        rv$render_import[[x]]$image_fit %||% "fit"
      borde_forma <- isolate(input[[paste0("image_border_", x)]]) %||%
        rv$render_import[[x]]$preserve_shape_border %||% FALSE
      ancho_foto <- isolate(input[[paste0("image_width_", x)]]) %||%
        rv$render_import[[x]]$image_width_cm %||% 5
      ubicacion <- image_field_locations()[[x]] %||% "inline"
      en_forma <- "shape" %in% ubicacion
      fuera_forma <- "inline" %in% ubicacion
      div(class = "campo-fila",
        div(class = "campo-nombre", paste0("{{", x, "}}")),
        div(
          selectInput(paste0("map_", x), t("ui.mapping.source"), choices = ch,
                      selected = sel, width = "100%",
                      selectize = !identical(rv$tipo, "imagen")),
          if (identical(rv$tipo, "word")) tagList(
            selectInput(paste0("render_", x), t("ui.mapping.render_as"),
              choices = stats::setNames(c("text", "qr", "image"),
                c(t("ui.mapping.text"), t("ui.mapping.qr"), t("ui.mapping.image"))),
              selected = tip, width = "100%"),
            conditionalPanel(sprintf("input.render_%s == 'image'", x),
              if (en_forma) tagList(
                selectInput(paste0("image_fit_", x), t("ui.mapping.fit_label"),
                  choices = stats::setNames(c("fit", "fill"),
                    c(t("ui.mapping.fit"), t("ui.mapping.fill"))),
                  selected = encuadre, width = "100%"),
                checkboxInput(paste0("image_border_", x),
                  t("ui.mapping.border"), value = isTRUE(borde_forma))),
              if (fuera_forma)
                numericInput(paste0("image_width_", x), t("ui.mapping.width"),
                  value = ancho_foto, min = 0.2, max = 100,
                  step = 0.5, width = "220px"))),
          conditionalPanel(sprintf("input.map_%s == '%s'", x, SOURCE_MANUAL),
            if (largo) textAreaInput(paste0("man_", x), NULL, value = man, rows = 2, width = "100%", placeholder = t("ui.mapping.placeholder"))
            else textInput(paste0("man_", x), NULL, value = man, width = "100%",
                           placeholder = t("ui.mapping.placeholder_url"))),
          conditionalPanel(sprintf("input.map_%s == '%s'", x, SOURCE_DATE),
            dateInput(paste0("fec_", x), NULL, value = fec, format = "dd/mm/yyyy", language = current_language(), width = "100%"))
        ))
    }, error = function(e)
      div(class = "campo-fila campo-error", div(class = "campo-nombre", paste0("{{", x, "}}")),
          p(class = "small text-danger mb-0", t("ui.mapping.render_error"))))
  }))
})
output$mapeo <- renderUI({
  if (!identical(rv$tipo, "word")) return(NULL)
  mapping_controls()
})
output$studio_mapeo <- renderUI({
  if (!identical(rv$tipo, "imagen")) return(NULL)
  mapping_controls()
})
outputOptions(output, "studio_mapeo", suspendWhenHidden = FALSE)
