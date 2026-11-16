# Servidor de la aplicación Shiny

# Cada módulo se evalúa en el entorno de esta misma sesión. Así, las
# funciones y los observadores comparten rv, input, output y session.
cargar_modulo_servidor <- function(nombre) {
  archivo <- system.file("app", "modulos", "servidor",
    paste0(nombre, ".R"), package = "quipu", mustWork = TRUE)
  sys.source(archivo, envir = parent.frame())
  invisible(NULL)
}

server <- function(input, output, session) {
  # Los controles reactivos del servidor usan el mismo icono SVG que la UI.
  # La UI se ejecuta en otro entorno; importar aquí evita errores en renderUI().
  source(file.path(system.file("app", package = "quipu"),
                   "modulos", "componentes_ui.R"), local = TRUE)
  rv <- reactiveValues(datos = NULL, plantilla = NULL, tipo = NULL, campos_word = character(),
                       elementos = list(), resultado = NULL, plantilla_orig = NULL,
                       heredar = list(), manual = NULL, man_ver = 0,
                       render_import = list(), fuente_render = list(),
                       selected_element_id = NULL, studio_deselected = FALSE,
                       studio_sources = list(), studio_explicit = character(),
                       studio_manuals = list(), studio_last_seq = list(),
                       studio_epoch = 0L, studio_latest_field = NULL)
  # Errors are reported in DATA; importing never changes the selected tab.
  data_error <- reactiveVal(NULL)
  S <- req
  local_addin <- (session$request$REMOTE_ADDR %||% "") %in%
    c("127.0.0.1", "::1", "::ffff:127.0.0.1")
  # La aplicación usa solamente dxpdf para Word. Certificate exporta sin conversor DOCX.
  pdf_detection_revision <- reactiveVal(0L)
  pdf_test_status <- reactiveVal(NULL)
  preview_files <- new.env(parent = emptyenv())
  preview_files$docx <- NULL
  preview_files$pdf <- NULL
  preview_files$args <- NULL
  preview_files$revision <- 0L
  preview_files$old_files <- character()
  preview_dir <- tempfile("quipu_preview_session_")
  dir.create(preview_dir)

  # Recursos privados de cada sesión
  cargar_modulo_servidor("archivos_sesion")
  # Private PDF endpoint per Shiny session, never a public www/ asset.
  preview_pdf_url <- session$registerDataObj(
    "quipu_preview_pdf", preview_files,
    function(data, req) {
      path <- data$pdf
      if (is.null(path) || !file.exists(path))
        return(list(status = 404L, headers = list("Cache-Control" = "no-store"),
                    body = "Preview is not available."))
      size <- file.info(path)$size
      if (!is.finite(size) || size > 60 * 1024^2)
        return(list(status = 413L, headers = list(), body = "Preview file is too large."))
      list(status = 200L, headers = list(
             "Content-Type" = "application/pdf", "Cache-Control" = "no-store",
             "X-Content-Type-Options" = "nosniff"),
           body = readBin(path, what = "raw", n = size))
    })


  # Funciones auxiliares de la sesión
  cargar_modulo_servidor("auxiliares_sesion")

  # Autenticación y estado de Google Sheets
  cargar_modulo_servidor("google_autenticacion")

  # Detección de pestañas del origen y selector de hojas
  cargar_modulo_servidor("hojas_fuentes")

  # Carga, errores y sincronización de datos
  cargar_modulo_servidor("datos_importacion")

  observeEvent(input$ej_oficios, {
    google_loaded_private(FALSE)
    data_error(NULL)
    rv$datos <- leer_datos(ruta_ej("datos_ejemplo.xlsx"), hoja = "oficios")
    poner_plantilla(ruta_ej("oficio_invitacion.docx"), "word")
  })
  observeEvent(input$ej_certs, {
    google_loaded_private(FALSE)
    data_error(NULL)
    rv$datos <- leer_datos(ruta_ej("datos_ejemplo.xlsx"), hoja = "certificados")
    rv$elementos <- leer_diseno(ruta_ej("certificado_diseno.json"))
    poner_plantilla(ruta_ej("certificado_fondo.png"), "imagen")
  })
  observeEvent(input$ir_plantilla, {
    S(rv$datos)
    updateTabsetPanel(session, "nav", selected = "template")
  })
  # Visualización de la tabla y estado de datos
  cargar_modulo_servidor("datos_vista")

  # Edición de tablas manuales
  cargar_modulo_servidor("datos_manuales")

  # Carga de plantillas Word e imágenes
  cargar_modulo_servidor("plantillas_entrada")

  # Edición de campos de plantillas Word
  cargar_modulo_servidor("plantillas_campos")

  # Preparación de tipos de campo y opciones de imagen
  cargar_modulo_servidor("campos_renderizado")

  # Campos visibles de asignación
  cargar_modulo_servidor("mapeo_interfaz")

  observeEvent(rv$datos, {
    cp <- campos(); cols <- names(rv$datos)
    ch <- opciones_col(cols)
    auto <- tryCatch(mapeo_automatico(cp, cols), error = function(e) list())
    # Word keeps its original source controls. Certificate sources are kept in
    # sync by a lightweight browser message, not repeated updateSelectInput()
    # calls that interrupt an open dropdown.
    if (identical(rv$tipo, "word")) for (x in cp) tryCatch({
      prev <- input[[paste0("map_", x)]]
      conserva <- !is.null(prev) && (prev %in% c(cols, HOY, FECHA) ||
        (identical(prev, MANUAL) && nzchar(input[[paste0("man_", x)]] %||% "")))
      sel <- if (conserva) prev else (auto[[x]] %||% MANUAL)
      updateSelectInput(session, paste0("map_", x), choices = ch, selected = sel)
    }, error = function(e) NULL)
  }, ignoreNULL = FALSE)

  # Each image-certificate marker has one authoritative source, shared by all
  # objects referencing it. Data and Properties are views of the same mapping.
  observe({
    if (!identical(rv$tipo, "imagen") || is.null(rv$plantilla)) return()
    cp <- campos()
    cols <- names(rv$datos)
    previous <- isolate(rv$studio_sources)
    next_sources <- quipu:::.studio_fuentes_iniciales(
      cp, cols, previous, isolate(rv$studio_explicit))
    if (!identical(next_sources, previous)) {
      rv$studio_latest_field <- NULL
      rv$studio_sources <- next_sources
    }
  })

  # These actions are emitted only for actual user input, not when Shiny
  # updates a dropdown programmatically. That avoids stale mapping feedback.
  observeEvent(input$studio_mapping_action, {
    if (!identical(rv$tipo, "imagen")) return()
    a <- input$studio_mapping_action
    # The browser may change a newly inserted marker before studio_fields
    # flushes. Validate against the current objects, not a delayed UI cache.
    available <- setdiff(unique(unlist(lapply(rv$elementos,
      function(e) campos_en_texto(e$texto)), use.names = FALSE)), .oculto)
    if (!is.list(a) || !is.character(a$field) || length(a$field) != 1L ||
        is.na(a$field) || !a$field %in% available ||
        !is.numeric(a$epoch) || length(a$epoch) != 1L ||
        !identical(as.integer(a$epoch), as.integer(rv$studio_epoch))) return()
    field <- a$field
    if (!is.numeric(a$seq) || length(a$seq) != 1L ||
        !is.finite(a$seq) || a$seq <= (rv$studio_last_seq[[field]] %||% 0)) return()
    rv$studio_last_seq[[field]] <- a$seq
    if (identical(a$kind, "source")) {
      source <- a$value
      # Reply even when rejected or unchanged, so the browser does not remain
      # optimistic forever and a stale response cannot undo the last choice.
      if (quipu:::.studio_fuente_valida(field, source, available, names(rv$datos))) {
        rv$studio_explicit <- union(rv$studio_explicit, field)
        if (!identical(rv$studio_sources[[field]], source)) {
          updated <- rv$studio_sources
          updated[[field]] <- source
          rv$studio_sources <- updated
        }
      }
      requested_seq <- a$seq
      requested_epoch <- rv$studio_epoch
      # Capture all reactive values while the observer is running. onFlushed()
      # runs AFTER the reactive flush, outside a reactive consumer; reading
      # rv$studio_sources or rv$datos inside its callback throws and can leave
      # the entire Shiny UI in its busy/disabled state.
      acknowledged_source <- quipu:::.studio_fuente_efectiva(
        field, rv$studio_sources, names(rv$datos))
      session$onFlushed(function() {
        session$sendCustomMessage("chasqui_studio_mapping_ack", list(
          field = field, seq = requested_seq,
          epoch = requested_epoch, source = acknowledged_source))
      }, once = TRUE)
    } else if (identical(a$kind, "manual")) {
      if (!is.character(a$value) || length(a$value) != 1L || is.na(a$value) ||
          nchar(a$value, type = "bytes") > 50000L) return()
      updated <- rv$studio_manuals
      if (!identical(updated[[field]], a$value)) {
        updated[[field]] <- a$value
        rv$studio_manuals <- updated
      }
    }
  })
  # Send only the canonical values; do not rebuild or reinitialize native
  # dropdowns. The client ignores state older than its newest local selection.
  observeEvent(list(rv$studio_sources, rv$studio_epoch, names(rv$datos), campos()), {
    if (!identical(rv$tipo, "imagen")) return()
    cp <- campos()
    sources <- stats::setNames(lapply(cp, function(field)
      quipu:::.studio_fuente_efectiva(field, rv$studio_sources, names(rv$datos))), cp)
    state <- list(sources = sources, last_seq = isolate(rv$studio_last_seq),
      epoch = rv$studio_epoch)
    session$onFlushed(function()
      session$sendCustomMessage("chasqui_studio_mapping_state", state), once = TRUE)
  })
  observeEvent(rv$studio_manuals, {
    if (!identical(rv$tipo, "imagen")) return()
    for (field in names(rv$studio_manuals)) {
      value <- rv$studio_manuals[[field]]
      if (!identical(input[[paste0("man_", field)]], value))
        updateTextInput(session, paste0("man_", field), value = value)
      if (!identical(input[[paste0("studio_man_", field)]], value))
        updateTextInput(session, paste0("studio_man_", field), value = value)
    }
  })

  # Valores de las fuentes asignadas
  cargar_modulo_servidor("mapeo_valores")

  # Asignación final de datos y configuración de documentos
  cargar_modulo_servidor("configuracion_documentos")

  # Editor de certificados
  # A selected element is tracked by immutable ID, never by list position.
  # Only refresh the selector when its labels/IDs actually change. This avoids
  # unnecessary UI updates when dragging sliders or editing appearance.
  ultimas_etiquetas <- reactiveVal(NULL)
  observeEvent(rv$elementos, {
    els <- quipu:::.normalizar_elementos_diseno(rv$elementos)
    if (!identical(els, rv$elementos)) {
      rv$elementos <- els
      return()
    }
    ch <- etiquetas(els)
    ids <- unname(ch)
    sel <- rv$selected_element_id
    if (!length(ids)) sel <- NULL
    else if (!is.null(sel) && !sel %in% ids) sel <- ids[[1L]]
    else if (is.null(sel) && !isTRUE(rv$studio_deselected)) sel <- ids[[1L]]
    if (!identical(rv$selected_element_id, sel)) rv$selected_element_id <- sel
    if (!identical(ch, ultimas_etiquetas()) ||
        !identical(isolate(input$el_sel) %||% "", sel %||% "")) {
      ultimas_etiquetas(ch)
      updateRadioButtons(session, "el_sel", choices = if (length(ch))
        c("No selection" = "", ch) else c("(no elements yet)" = ""),
        selected = sel %||% "")
    }
  }, ignoreNULL = FALSE)

  elegido <- reactive(quipu:::.indice_elemento_diseno(rv$elementos, rv$selected_element_id))

  observeEvent(input$el_sel, {
    id <- input$el_sel
    if (identical(id, "")) {
      rv$studio_deselected <- TRUE
      if (!is.null(rv$selected_element_id)) rv$selected_element_id <- NULL
    } else if (!is.null(quipu:::.indice_elemento_diseno(rv$elementos, id))) {
      rv$studio_deselected <- FALSE
      if (!identical(rv$selected_element_id, id)) rv$selected_element_id <- id
    }
  })

  # Changing size or position never reconstructs the Source dropdowns.
  # Only the selected object's identity, type or marker names do.
  studio_field_context <- reactiveVal(list(id = NULL, fields = character(), type = NULL))
  observe({
    i <- elegido()
    e <- if (is.null(i)) NULL else rv$elementos[[i]]
    context <- list(id = e$id %||% NULL,
      fields = quipu:::.studio_campos_objeto(e), type = e$tipo %||% NULL)
    if (!identical(context, isolate(studio_field_context())))
      studio_field_context(context)
  })

  output$studio_source_select <- renderUI({
    context <- studio_field_context()
    if (is.null(context$id)) return(NULL)
    fields <- context$fields
    cols <- names(rv$datos)
    if (!length(fields)) {
      if (context$type %in% c("qr", "imagen")) return(tagList(
        selectInput("studio_media_field", "Data source", choices = c(
          "— Use literal content above —" = "", stats::setNames(cols, cols)),
          selected = "", width = "100%", selectize = FALSE),
        p(class = "text-muted small", "Choose a column to create a linked field.")))
      return(p(class = "text-muted small",
        "Manual text. Use Insert dynamic field to link spreadsheet data."))
    }
    options <- opciones_col(cols)
    tagList(
      div(class = "ch-studio-sources-heading", icon("link"),
        if (identical(context$type, "texto")) "Dynamic fields in this text" else "Data source"),
      lapply(fields, function(field) {
        chosen <- quipu:::.studio_fuente_efectiva(
          field, isolate(rv$studio_sources), cols)
        if (!chosen %in% unname(options)) chosen <- MANUAL
        div(class = "ch-studio-source-item",
          tags$div(class = "ch-studio-source-label", paste0("{{", field, "}}")),
          selectInput(paste0("studio_src_", field), "Value from", choices = options,
                      selected = chosen, width = "100%", selectize = FALSE),
          conditionalPanel(sprintf("input[%s] == %s",
              as.character(jsonlite::toJSON(paste0("studio_src_", field), auto_unbox = TRUE)),
              as.character(jsonlite::toJSON(MANUAL, auto_unbox = TRUE))),
            textInput(paste0("studio_man_", field), "Manual value",
              value = isolate(rv$studio_manuals[[field]]) %||% "", width = "100%")))
      }),
      if (length(fields) > 1L) p(class = "text-muted small",
        "Each marker has one mapping shared by all objects. Fixed text stays unchanged."))
  })

  observeEvent(input$studio_media_action, {
    a <- input$studio_media_action
    if (!identical(rv$tipo, "imagen") || !is.list(a) ||
        !is.character(a$id) || !is.character(a$field) ||
        length(a$id) != 1L || length(a$field) != 1L ||
        !a$field %in% names(rv$datos)) return()
    i <- quipu:::.indice_elemento_diseno(rv$elementos, a$id)
    if (is.null(i) || !rv$elementos[[i]]$tipo %in% c("qr", "imagen")) return()
    rv$elementos <- quipu:::.actualizar_elemento_diseno(rv$elementos,
      a$id, list(texto = paste0("{{", a$field, "}}")))
  })

  observeEvent(rv$selected_element_id, {
    # Keep the radio input backing conditionalPanel(el_sel) in sync with the
    # canvas, including deselect/reselect of the same object. Updating only
    # when rv$elementos changes leaves Properties blank until an object moves.
    current_id <- rv$selected_element_id %||% ""
    updateRadioButtons(session, "el_sel", selected = current_id)
    i <- elegido(); S(i)
    e <- rv$elementos[[i]]
    # Prevent old controls from overwriting the newly selected element while
    # Shiny processes the update messages in this flush cycle.
    for (id in c("el_tipo", "el_texto", "el_x", "el_y", "el_tam", "el_ancho", "el_alto_texto",
                 "el_image_width", "el_image_height", "el_image_fit",
                 "el_qr_fondo", "el_color"))
      freezeReactiveValue(input, id)
    updateRadioButtons(session, "el_tipo", selected = e$tipo %||% "texto")
    updateTextAreaInput(session, "el_texto", value = e$texto)
    updateSliderInput(session, "el_x", value = e$x)
    updateSliderInput(session, "el_y", value = e$y)
    updateSliderInput(session, "el_tam", value = e$tam)
    updateSliderInput(session, "el_ancho", value = e$ancho %||% 0)
    updateSliderInput(session, "el_alto_texto", value = e$alto_texto %||% 0)
    updateSliderInput(session, "el_image_width", value = e$image_width %||% 20)
    updateSliderInput(session, "el_image_height", value = e$image_height %||% 25)
    updateRadioButtons(session, "el_image_fit", selected = e$image_fit %||% "fit")
    updateRadioButtons(session, "el_qr_fondo", selected = e$qr_fondo %||% "white")
    session$sendCustomMessage("setColor", e$color)
  })

  observeEvent(list(input$el_tipo, input$el_texto, input$el_x, input$el_y, input$el_tam, input$el_ancho, input$el_alto_texto, input$el_color,
                    input$el_image_width, input$el_image_height, input$el_image_fit,
                    input$el_qr_fondo), {
    i <- elegido(); S(i)
    e <- rv$elementos[[i]]
    nuevo <- e
    nuevo$tipo <- input$el_tipo %||% e$tipo %||% "texto"
    nuevo$texto <- input$el_texto %||% e$texto
    nuevo$x <- input$el_x %||% e$x; nuevo$y <- input$el_y %||% e$y
    # Text size and typography are owned by the contextual toolbar; the
    # hidden QR slider must never overwrite the selected text's typography.
    nuevo$tam <- if (identical(e$tipo, "qr")) input$el_tam %||% e$tam else e$tam
    nuevo$ancho <- input$el_ancho %||% e$ancho %||% 0
    nuevo$alto_texto <- input$el_alto_texto %||% e$alto_texto %||% 0
    nuevo$color <- if (identical(e$tipo, "qr")) input$el_color %||% e$color else e$color
    nuevo$alineacion <- e$alineacion
    nuevo$fuente <- e$fuente
    nuevo$negrita <- e$negrita; nuevo$cursiva <- e$cursiva
    nuevo$image_width <- input$el_image_width %||% e$image_width %||% 20
    nuevo$image_height <- input$el_image_height %||% e$image_height %||% 25
    nuevo$image_fit <- input$el_image_fit %||% e$image_fit %||% "fit"
    nuevo$qr_fondo <- input$el_qr_fondo %||% e$qr_fondo %||% "white"
    # Validate a single object's change without touching other elements.
    if (!isTRUE(all.equal(nuevo, e))) {
      cambios <- nuevo[setdiff(names(nuevo), "id")]
      actualizado <- tryCatch(quipu:::.actualizar_elemento_diseno(
        rv$elementos, rv$selected_element_id, cambios), error = function(e) e)
      if (inherits(actualizado, "error")) aviso(conditionMessage(actualizado))
      else rv$elementos <- actualizado
    }
  }, ignoreInit = TRUE)

  # Edición directa y formato de texto en certificados
  cargar_modulo_servidor("certificados_formato")

  observeEvent(input$studio_action, {
    a <- input$studio_action
    if (!is.list(a)) return()
    accepted <- FALSE
    # Even an invalid/rejected operation must release the browser's pending
    # geometry lock. Otherwise later renders remain deferred indefinitely.
    if (identical(a$kind, "move") || identical(a$kind, "resize")) {
      nonce <- a$nonce
      object_id <- a$id
      if (!is.null(nonce) && length(nonce) == 1L) on.exit({
        status <- accepted
        session$onFlushed(function() session$sendCustomMessage(
          "chasqui_studio_ack", list(nonce = nonce, id = object_id,
                                     accepted = status)), once = TRUE)
      }, add = TRUE)
    }
    if (identical(a$kind, "deselect") && identical(rv$tipo, "imagen")) {
      rv$studio_deselected <- TRUE
      if (!is.null(rv$selected_element_id)) rv$selected_element_id <- NULL
      updateRadioButtons(session, "el_sel", selected = "")
      return()
    }
    if (!is.character(a$id) || length(a$id) != 1L) return()
    i <- quipu:::.indice_elemento_diseno(rv$elementos, a$id)
    if (is.null(i) || !identical(rv$tipo, "imagen")) return()
    if (identical(a$kind, "select")) {
      rv$studio_deselected <- FALSE
      if (!identical(rv$selected_element_id, a$id)) rv$selected_element_id <- a$id
      return()
    }
    changes <- quipu:::.studio_geometria(a, rv$elementos[[i]])
    if (is.null(changes)) return()
    rv$selected_element_id <- a$id
    updated <- tryCatch(quipu:::.actualizar_elemento_diseno(
      rv$elementos, a$id, changes), error = function(e) e)
    if (inherits(updated, "error")) {aviso(conditionMessage(updated)); return()}
    rv$elementos <- updated
    if (!is.null(changes$x)) {
      updateSliderInput(session, "el_x", value = changes$x)
      updateSliderInput(session, "el_y", value = changes$y)
    }
    if (!is.null(changes$tam)) updateSliderInput(session, "el_tam", value = changes$tam)
    if (!is.null(changes$ancho)) {
      updateSliderInput(session, "el_ancho", value = changes$ancho)
      updateSliderInput(session, "el_alto_texto", value = changes$alto_texto)
    }
    if (!is.null(changes$image_width)) {
      updateSliderInput(session, "el_image_width", value = changes$image_width)
      updateSliderInput(session, "el_image_height", value = changes$image_height)
    }
    accepted <- TRUE
  })

  # Acciones de los objetos del certificado
  cargar_modulo_servidor("certificados_objetos")


  # Datos y valores de previsualización
  cargar_modulo_servidor("previsualizacion_valores")

  # Configuración y diagnóstico de motores PDF
  cargar_modulo_servidor("configuracion_pdf")
  # Previsualización de plantillas DOCX en PDF
  cargar_modulo_servidor("previsualizacion_pdf")

  # Previsualización y sincronización del editor de certificados
  cargar_modulo_servidor("previsualizacion_certificados")

  # Opciones de QR para plantillas Word
  cargar_modulo_servidor("opciones_qr_word")

  # Resumen de la generación de documentos
  cargar_modulo_servidor("resumen_generacion")

  # Generación y descargas de documentos
  cargar_modulo_servidor("generacion_documentos")

  # Descarga de un documento individual
  cargar_modulo_servidor("descargas_individuales")

}

server
