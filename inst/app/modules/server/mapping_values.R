# Map fields to columns and manual values

observe({
  if (!identical(rv$tipo, "word") || is.null(rv$plantilla)) return()
  cp <- template_fields()
  for (x in cp) {
    sel <- input[[paste0("map_", x)]]
    if (is.null(sel) || identical(rv$fuente_render[[x]], sel)) next
    rv$fuente_render[[x]] <- sel
    importado <- rv$render_import[[x]]
    tip <- if (!is.null(importado) && identical(importado$source, sel))
      importado$type else initial_field_type(x, sel)
    updateSelectInput(session, paste0("render_", x), selected = tip)
  }
})

field_image_options <- reactive({
  cp <- names(field_render_types())[field_render_types() == "image"]
  stats::setNames(lapply(cp, function(x) {
    ubicacion <- image_field_locations()[[x]] %||% "inline"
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

field_mapping <- reactive({
  cp <- template_fields()
  # The Fields panel may not have been opened yet: use the same automatic
  # match it would show, so the first preview is already filled in.
  automatic <- tryCatch(as.list(auto_map_fields(cp, names(rv$datos))),
                        error = function(e) list())
  initial <- function(x) {
    kept <- rv$heredar[[x]]$sel
    if (isTRUE(kept %in% unname(column_choices(names(rv$datos))))) kept
    else automatic[[x]] %||% SOURCE_MANUAL
  }
  stats::setNames(lapply(cp, function(x) {
    o <- if (identical(rv$tipo, "imagen"))
      QuipuDocs:::.studio_effective_source(x, rv$studio_sources, names(rv$datos))
    else input[[paste0("map_", x)]] %||% initial(x)
    m <- if (identical(o, SOURCE_MANUAL)) list(origin = "manual",
      value = if (identical(rv$tipo, "imagen"))
        rv$studio_manuals[[x]] %||% ""
      else input[[paste0("man_", x)]] %||% rv$heredar[[x]]$man %||% "")
    else if (identical(o, SOURCE_TODAY)) list(origin = "today", value = "")
    else if (identical(o, SOURCE_DATE)) list(origin = "manual", value = format_date(input[[paste0("fec_", x)]] %||% Sys.Date(),
        language = current_language()))
    else list(origin = "column", value = o)
    if (identical(rv$tipo, "word")) {
      m$render_as <- input[[paste0("render_", x)]] %||%
        initial_field_type(x, o)
      if (identical(m$render_as, "image")) {
        ubi <- image_field_locations()[[x]] %||% "inline"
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
