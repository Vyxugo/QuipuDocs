# Previsualización y sincronización del editor de certificados

# Previsualización de certificados
# Exact Preview also coalesces quick data-source changes. Export is never
# delayed and uses the current mappings, not this preview snapshot.
vista_imagen_args <- debounce(reactive({
  req(identical(rv$tipo, "imagen"), rv$plantilla)
  list(path = rv$plantilla, elements = rv$elementos,
    values = valores_vista(), unassigned = campos_preview_libres())
}), 350)
output$vista <- renderImage({
  S(identical(rv$tipo, "imagen"), rv$plantilla,
    identical(input$studio_mode %||% "edit", "preview"))
  a <- vista_imagen_args()
  els <- a$elements
  v <- a$values
  attr(v, "chasqui_preview_unassigned") <- a$unassigned
  img <- renderizar_imagen(a$path, els, v, ancho_salida = 1100,
    image_cache_dir = if (any(vapply(els, function(e) identical(e$tipo, "imagen"),
                                  logical(1)))) obtener_cache_imagenes() else NULL,
    allow_local_images = FALSE, preview = TRUE)
  f <- tempfile(fileext = ".png"); magick::image_write(img, f)
  list(src = f, contentType = "image/png", alt = "Preview", width = "100%")
}, deleteFile = TRUE)
# Preview can be revealed by JavaScript without a Shiny layout rebind.
outputOptions(output, "vista", suspendWhenHidden = FALSE)

# Browser-first certificate editor. Static background and each object are
# rendered separately. Dragging/resizing happens in JS; R is notified only
# at pointerup. Exact export appearance remains available in Preview mode.
studio_bg_path <- NULL
studio_bg_data <- NULL
studio_bg_sent <- FALSE
studio_asset_cache <- new.env(parent = emptyenv())
studio_render_revision <- 0L
studio_last_sent_objects <- NULL
# Collapse rapid Source/row/property changes before producing expensive QR
# and image assets. Pointer movement is still immediate in the browser;
# downloads use the authoritative state without this delay.
studio_snapshot <- debounce(reactive({
  req(identical(rv$tipo, "imagen"), rv$plantilla)
  list(path = rv$plantilla, els = rv$elementos, values = valores_vista(),
       unassigned = campos_preview_libres())
}), 220)
observe({
  snapshot <- studio_snapshot()
  els <- snapshot$els
  v <- snapshot$values
  unassigned <- snapshot$unassigned
  if (!identical(studio_bg_path, snapshot$path) || is.null(studio_bg_data)) {
    studio_bg_path <<- snapshot$path
    studio_bg_data <<- tryCatch(quipu:::.studio_background(snapshot$path),
      error = function(e) NULL)
    studio_asset_cache <<- new.env(parent = emptyenv())
    studio_bg_sent <<- FALSE
    studio_last_sent_objects <<- NULL
  }
  bg <- studio_bg_data
  if (is.null(bg)) return()
  cache_dir <- if (any(vapply(els, function(e) identical(e$tipo, "imagen"), logical(1))))
    obtener_cache_imagenes() else NULL
  refs <- attr(v, "chasqui_image_refs")
  objects <- lapply(els, function(el) {
    fields <- campos_en_texto(el$texto)
    data_values <- v[intersect(fields, names(v))]
    selected_refs <- if (is.list(refs)) refs[intersect(fields, names(refs))] else NULL
    key <- list(el$tipo, el$texto, el$tam, el$color, el$qr_fondo,
      el$image_width, el$image_height, el$image_fit, data_values,
      selected_refs, intersect(unassigned, fields))
    previous <- studio_asset_cache[[el$id]]
    if (!is.null(previous) && identical(key, previous$key)) {
      object <- previous$object
    } else {
      object <- tryCatch(quipu:::.studio_objeto(el, v, bg$width, bg$height,
        cache_dir, unassigned), error = function(e) list(
          id = el$id, type = el$tipo, text = "", error = "Element unavailable",
          src = NULL))
      studio_asset_cache[[el$id]] <- list(key = key, object = object)
    }
    # Geometry changes must not rerun the image / QR renderer.
    object$x <- el$x
    object$y <- el$y
    object$size <- el$tam
    object$width <- el$image_width %||% 20
    object$height <- el$image_height %||% 25
    object$text_width <- el$ancho %||% 0
    object$text_height <- el$alto_texto %||% 0
    object$font <- quipu:::.fuente_im(el$fuente)
    object$font_source <- el$fuente
    object$align <- el$alineacion
    object$bold <- isTRUE(el$negrita)
    object$italic <- isTRUE(el$cursiva)
    object$color <- el$color
    object
  })
  # Avoid sending and reconciling an identical canvas. Comparisons are done
  # against the last DELIVERED payload (not an unsent reactive calculation).
  if (isTRUE(studio_bg_sent) && identical(objects, studio_last_sent_objects)) return()
  studio_render_revision <<- studio_render_revision + 1L
  revision <- studio_render_revision
  msg <- list(background = if (isTRUE(studio_bg_sent)) NULL else bg,
    elements = objects, selected = isolate(rv$selected_element_id) %||% NULL,
    revision = revision)
  session$onFlushed(function() {
    if (identical(revision, studio_render_revision)) {
      session$sendCustomMessage("chasqui_studio_render", msg)
      studio_bg_sent <<- TRUE
      studio_last_sent_objects <<- objects
    }
  }, once = TRUE)
})
observeEvent(rv$selected_element_id, {
  if (identical(rv$tipo, "imagen"))
    session$sendCustomMessage("chasqui_studio_select", rv$selected_element_id %||% NULL)
})
