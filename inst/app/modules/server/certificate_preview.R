# Render and synchronize the certificate canvas

certificate_preview_args <- debounce(reactive({
  req(identical(rv$tipo, "imagen"), rv$plantilla)
  list(path = rv$plantilla, elements = rv$elementos,
       values = preview_values(), unassigned = unassigned_preview_fields())
}), 350)
# Unchanged text, background and measurements are reused between previews.
certificate_preview_cache <- new.env(parent = emptyenv())
certificate_preview_cache_path <- NULL
output$vista <- renderImage({
  req(identical(rv$tipo, "imagen"), rv$plantilla,
      identical(input$studio_mode %||% "edit", "preview"))
  a <- certificate_preview_args()
  # Never show an object at its previous position while the change settles.
  req(identical(a$path, rv$plantilla), identical(a$elements, rv$elementos),
      cancelOutput = TRUE)
  if (!identical(certificate_preview_cache_path, a$path) ||
      get0(".text_cached_pixels", envir = certificate_preview_cache,
           ifnotfound = 0) > 10e6) {
    certificate_preview_cache <<- new.env(parent = emptyenv())
    certificate_preview_cache_path <<- a$path
  }
  els <- a$elements
  v <- a$values
  attr(v, "quipu_preview_unassigned") <- a$unassigned
  img <- render_certificate(a$path, els, v, output_width = 1100,
                            image_cache_dir = if (any(vapply(els, function(e) identical(e$type, "image"),
                                                             logical(1)))) get_image_cache() else NULL,
                            allow_local_images = FALSE, preview = TRUE,
                            language = current_language(),
                            render_cache = certificate_preview_cache)
  f <- tempfile(fileext = ".png"); magick::image_write(img, f)
  list(src = f, contentType = "image/png", alt = t("ui.certificate.preview_alt"), width = "100%")
}, deleteFile = TRUE)
# Preview can be revealed by JavaScript without a Shiny layout rebind.
outputOptions(output, "vista", suspendWhenHidden = FALSE)

# Browser-first certificate editor. Static background and each object are
# rendered separately. Dragging/resizing happens in JS; R is notified only
# at pointerup. Exact export appearance remains available in Preview mode.
studio_bg_path <- NULL
studio_bg_data <- NULL
studio_export_dimensions <- NULL
studio_export_dpi <- 300L
studio_bg_sent <- FALSE
studio_asset_cache <- new.env(parent = emptyenv())
studio_render_revision <- 0L
studio_last_sent_objects <- NULL
# Collapse rapid Source/row/property changes before producing expensive QR
# and image assets. Pointer movement is still immediate in the browser;
# downloads use the authoritative state without this delay.
studio_snapshot <- debounce(reactive({
  req(identical(rv$tipo, "imagen"), rv$plantilla)
  list(path = rv$plantilla, els = rv$elementos, values = preview_values(),
       unassigned = unassigned_preview_fields())
}), 220)
observe({
  snapshot <- studio_snapshot()
  # The editor text layers follow the resolution selected for PDF export.
  # Changing DPI invalidates only the text raster, not the design itself.
  dpi <- tryCatch(QuipuDocs:::.validate_certificate_dpi(
    input$certificado_dpi %||% 300L), error = function(e) studio_export_dpi)
  els <- snapshot$els
  v <- snapshot$values
  unassigned <- snapshot$unassigned
  if (!identical(studio_bg_path, snapshot$path) || is.null(studio_bg_data)) {
    studio_bg_path <<- snapshot$path
    studio_bg_data <<- tryCatch(QuipuDocs:::.studio_background_image(snapshot$path),
                                error = function(e) NULL)
    studio_export_dimensions <<- tryCatch(
      QuipuDocs:::.certificate_pixel_dimensions(snapshot$path, dpi = dpi),
      error = function(e) NULL)
    studio_export_dpi <<- dpi
    studio_asset_cache <<- new.env(parent = emptyenv())
    studio_bg_sent <<- FALSE
    studio_last_sent_objects <<- NULL
  } else if (!identical(dpi, studio_export_dpi)) {
    studio_export_dimensions <<- tryCatch(
      QuipuDocs:::.certificate_pixel_dimensions(snapshot$path, dpi = dpi),
      error = function(e) NULL)
    studio_export_dpi <<- dpi
    # Keep the existing background and geometry; text cache keys include
    # export dimensions, so changed layers are regenerated on demand.
  }
  bg <- studio_bg_data
  if (is.null(bg)) return()
  cache_dir <- if (any(vapply(els, function(e) identical(e$type, "image"), logical(1))))
    get_image_cache() else NULL
  refs <- attr(v, "quipu_image_refs")
  objects <- lapply(els, function(el) {
    render_el <- QuipuDocs:::.studio_media_render_element(el, v)
    fields <- extract_text_fields(render_el$text)
    data_values <- v[intersect(fields, names(v))]
    selected_refs <- if (is.list(refs)) refs[intersect(fields, names(refs))] else NULL
    key <- list(el$type, render_el$text, el$size, el$color, el$qr_background,
                el$image_width, el$image_height, el$image_fit, data_values,
                selected_refs, intersect(unassigned, fields))
    if (identical(el$type, "text")) {
      # Text raster changes with every typographic/box property, not only
      # its value. Position is deliberately excluded: dragging stays instant.
      key <- c(key, list(el$font, el$alignment, el$bold, el$italic,
                         el$text_width, el$text_height,
                         if (el$text_width <= 0) el$x else NULL,
                         studio_export_dimensions))
    }
    previous <- studio_asset_cache[[el$id]]
    if (!is.null(previous) && identical(key, previous$key)) {
      object <- previous$object
    } else {
      draw_width <- if (identical(el$type, "text") &&
                        !is.null(studio_export_dimensions)) studio_export_dimensions[["width"]] else bg$width
      draw_height <- if (identical(el$type, "text") &&
                         !is.null(studio_export_dimensions)) studio_export_dimensions[["height"]] else bg$height
      object <- tryCatch(QuipuDocs:::.studio_render_element(render_el, v,
                                                            draw_width, draw_height, cache_dir, unassigned), error = function(e) list(
                                                              id = el$id, revision = el$revision, type = el$type,
                                                              x = el$x, y = el$y, text = "", src = NULL,
                                                              error_key = "errors.design_render_failed",
                                                              error = t("errors.design_render_failed")))
      studio_asset_cache[[el$id]] <- list(key = key, object = object)
    }
    # Geometry changes must not rerun the image / QR renderer.
    object$x <- el$x
    object$y <- el$y
    object$size <- el$size
    object$width <- el$image_width %||% 20
    object$height <- el$image_height %||% 25
    object$text_width <- el$text_width %||% 0
    object$text_height <- el$text_height %||% 0
    object$font <- QuipuDocs:::.resolve_image_font(el$font)
    object$font_source <- el$font
    object$alignment <- el$alignment
    object$bold <- isTRUE(el$bold)
    object$italic <- isTRUE(el$italic)
    object$color <- el$color
    object$revision <- el$revision
    object$source_column <- el$source_column
    object$template_text <- el$text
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
      session$sendCustomMessage("quipu_studio_render", msg)
      studio_bg_sent <<- TRUE
      studio_last_sent_objects <<- objects
    }
  }, once = TRUE)
})
observeEvent(rv$selected_element_id, {
  if (identical(rv$tipo, "imagen"))
    session$sendCustomMessage("quipu_studio_select", rv$selected_element_id %||% NULL)
})

