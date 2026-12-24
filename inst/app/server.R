# Load Shiny server modules into the current session environment.
load_server_module <- function(module_name) {
  module_file <- system.file("app", "modules", "server",
    paste0(module_name, ".R"), package = "QuipuDocs", mustWork = TRUE)
  sys.source(module_file, envir = parent.frame())
  invisible(NULL)
}

server <- function(input, output, session) {
  # Share SVG components with the UI.
  source(file.path(system.file("app", package = "QuipuDocs"),
                   "modules", "ui_components.R"), local = TRUE)
  rv <- reactiveValues(datos = NULL, plantilla = NULL, tipo = NULL, campos_word = character(),
                       elementos = list(), resultado = NULL, plantilla_orig = NULL,
                       heredar = list(), manual = NULL, man_ver = 0,
                       render_import = list(), fuente_render = list(),
                       selected_element_id = NULL, studio_deselected = FALSE,
                       studio_sources = list(), studio_explicit = character(),
                       studio_manuals = list(), studio_last_seq = list(),
                       studio_epoch = 0L, studio_latest_field = NULL)
  # Confirmed edit acknowledgements
  studio_acks <- new.env(parent = emptyenv())
  studio_ack_order <- character()
  studio_ack_key <- function(id, nonce) {
    if (!is.character(id) || length(id) != 1L || is.na(id) ||
        !is.numeric(nonce) || length(nonce) != 1L ||
        !is.finite(nonce)) return(NULL)
    paste0(id, ":", format(nonce, scientific = FALSE, trim = TRUE))
  }
  send_studio_ack <- function(channel, message) {
    key <- studio_ack_key(message$id, message$nonce)
    if (!is.null(key)) {
      if (!exists(key, envir = studio_acks, inherits = FALSE))
        studio_ack_order <<- c(studio_ack_order, key)
      assign(key, list(channel = channel, message = message), envir = studio_acks)
      if (length(studio_ack_order) > 2048L) {
        old <- head(studio_ack_order, length(studio_ack_order) - 2048L)
        rm(list = old, envir = studio_acks)
        studio_ack_order <<- tail(studio_ack_order, 2048L)
      }
    }
    session$onFlushed(function()
      session$sendCustomMessage(channel, message), once = TRUE)
  }
  replay_studio_ack <- function(id, nonce) {
    key <- studio_ack_key(id, nonce)
    if (is.null(key) || !exists(key, envir = studio_acks, inherits = FALSE))
      return(FALSE)
    record <- get(key, envir = studio_acks, inherits = FALSE)
    session$onFlushed(function()
      session$sendCustomMessage(record$channel, record$message), once = TRUE)
    TRUE
  }
  observeEvent(input$studio_sync_probe, {
    entries <- input$studio_sync_probe$entries
    if (!is.list(entries) || length(entries) > 256L) return()
    for (entry in entries) {
      if (!is.list(entry) || is.null(studio_ack_key(entry$id, entry$nonce))) next
      if (replay_studio_ack(entry$id, entry$nonce)) next
      index <- QuipuDocs:::.find_design_element_index(rv$elementos, entry$id)
      revision <- if (is.null(index)) NULL else rv$elementos[[index]]$revision
      safe <- !is.null(revision) && is.numeric(entry$base_revision) &&
        length(entry$base_revision) == 1L &&
        identical(as.integer(revision), as.integer(entry$base_revision))
      if (is.null(index) && identical(entry$kind, "create") &&
          is.numeric(entry$base_revision) && length(entry$base_revision) == 1L &&
          is.finite(entry$base_revision) && entry$base_revision == 0)
        safe <- TRUE
      session$sendCustomMessage("quipu_studio_probe", list(
        id = entry$id, nonce = entry$nonce, safe = safe))
    }
  })
  # Import errors remain within Data without changing the selected tab.
  data_error <- reactiveVal(NULL)
  S <- req
  # Behind a hosting proxy every visitor can look local, so deployments set
  # quipu.hosted to keep installation tools unavailable.
  local_addin <- !isTRUE(getOption("quipu.hosted", FALSE)) && (session$request$REMOTE_ADDR %||% "") %in%
    c("127.0.0.1", "::1", "::ffff:127.0.0.1")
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
  load_server_module("session_files")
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
  load_server_module("session_helpers")

  # Send only browser-facing translations for the active Shiny session.
  browser_translation_keys <- c(
    "ui.browser.data_uploading",
    "ui.browser.data_ready",
    "ui.browser.template_uploading",
    "ui.browser.template_uploaded",
    "ui.browser.background_uploading",
    "ui.browser.background_uploaded",
    "ui.browser.qr_source_missing",
    "ui.browser.image_source_missing",
    "ui.browser.media_unavailable",
    "ui.browser.qr_alt",
    "ui.browser.mapped_image_alt",
    "ui.browser.background_alt",
    "ui.browser.edit_manual_text",
    "ui.browser.object_type_text",
    "ui.browser.object_type_image",
    "ui.browser.object_type_qr",
    "ui.browser.zoom_fit",
    "ui.browser.pdf_page",
    "ui.browser.pdf_preview_failed",
    "ui.browser.pdf_preview_update_failed",
    "ui.browser.pdf_render_failed",
    "ui.browser.studio_saving",
    "ui.browser.studio_saved",
    "ui.browser.studio_error"
  )
  browser_i18n_dir <- file.path(getwd(), "i18n")
  browser_catalogs <- stats::setNames(lapply(c("en", "es"), function(language) {
    path <- file.path(browser_i18n_dir, paste0(language, ".json"))
    if (!file.exists(path)) {
      stop(sprintf("Quipu browser translation catalogue not found: %s", path),
           call. = FALSE)
    }
    jsonlite::fromJSON(path, simplifyVector = TRUE)
  }), c("en", "es"))
  browser_translation_keys <- c(
    browser_translation_keys,
    grep("^ui\\.static\\.", names(browser_catalogs$en), value = TRUE)
  )
  shiny::observeEvent(current_language(), {
    language <- current_language()
    catalog <- browser_catalogs[[language]]
    missing <- setdiff(browser_translation_keys, names(catalog))
    if (length(missing)) {
      stop(sprintf("Unknown Quipu browser message key: %s", missing[[1L]]),
           call. = FALSE)
    }
    messages <- catalog[browser_translation_keys]
    session$sendCustomMessage("quipu_i18n_catalog",
      list(language = language, messages = messages))
  }, ignoreInit = FALSE)
  load_server_module("google_authentication")
  load_server_module("sheet_sources")
  load_server_module("data_import")

  observeEvent(input$ej_oficios, {
    google_loaded_private(FALSE)
    data_error(NULL)
    rv$datos <- read_data(example_file_path("example_data.xlsx"), sheet = "oficios",
                          language = current_language())
    set_template(example_file_path("invitation_letter.docx"), "word")
  })
  observeEvent(input$ej_certs, {
    google_loaded_private(FALSE)
    data_error(NULL)
    rv$datos <- read_data(example_file_path("example_data.xlsx"), sheet = "certificados",
                          language = current_language())
    rv$elementos <- read_design(example_file_path("certificate_design.json"))
    set_template(example_file_path("certificate_background.png"), "imagen")
  })
  observeEvent(input$ir_plantilla, {
    S(rv$datos)
    updateTabsetPanel(session, "nav", selected = "template")
  })
  load_server_module("data_preview")
  load_server_module("manual_data")
  load_server_module("template_upload")
  load_server_module("template_fields")
  load_server_module("field_rendering")
  load_server_module("mapping_ui")

  # Per-object media sources.
  studio_media_sources <- reactiveVal(list())
  observeEvent(rv$elementos, {
    media <- Filter(function(e) e$type %in% c("image", "qr") &&
      is.character(e$source_column) && length(e$source_column) == 1L &&
      nzchar(e$source_column), rv$elementos)
    sources <- stats::setNames(lapply(media, `[[`, "source_column"),
      vapply(media, `[[`, character(1), "id"))
    if (!identical(sources, isolate(studio_media_sources())))
      studio_media_sources(sources)
  }, ignoreNULL = FALSE)

  observeEvent(rv$datos, {
    cp <- template_fields(); cols <- names(rv$datos)
    ch <- column_choices(cols)
    auto <- tryCatch(auto_map_fields(cp, cols), error = function(e) list())
    # Word keeps its original source controls. Certificate sources are kept in
    # sync by a lightweight browser message, not repeated updateSelectInput()
    # calls that interrupt an open dropdown.
    if (identical(rv$tipo, "word")) for (x in cp) tryCatch({
      prev <- input[[paste0("map_", x)]]
      conserva <- !is.null(prev) && (prev %in% c(cols, SOURCE_TODAY, SOURCE_DATE) ||
        (identical(prev, SOURCE_MANUAL) && nzchar(input[[paste0("man_", x)]] %||% "")))
      sel <- if (conserva) prev else (auto[[x]] %||% SOURCE_MANUAL)
      updateSelectInput(session, paste0("map_", x), choices = ch, selected = sel)
    }, error = function(e) NULL)
  }, ignoreNULL = FALSE)

  # Shared mappings for text markers and legacy media.
  observe({
    if (!identical(rv$tipo, "imagen") || is.null(rv$plantilla)) return()
    cp <- template_fields()
    cols <- names(rv$datos)
    previous <- isolate(rv$studio_sources)
    next_sources <- QuipuDocs:::.studio_initial_sources(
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
      function(e) extract_text_fields(e$text)), use.names = FALSE)), .hidden_fields)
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
      if (QuipuDocs:::.studio_valid_source(field, source, available, names(rv$datos))) {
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
      acknowledged_source <- QuipuDocs:::.studio_effective_source(
        field, rv$studio_sources, names(rv$datos))
      session$onFlushed(function() {
        session$sendCustomMessage("quipu_studio_mapping_ack", list(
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
      requested_seq <- a$seq
      requested_epoch <- rv$studio_epoch
      session$onFlushed(function() session$sendCustomMessage(
        "quipu_studio_mapping_ack", list(kind = "manual", field = field,
          seq = requested_seq, epoch = requested_epoch)), once = TRUE)
    }
  })
  # Send only the canonical values; do not rebuild or reinitialize native
  # dropdowns. The client ignores state older than its newest local selection.
  observeEvent(list(rv$studio_sources, rv$studio_epoch, names(rv$datos), template_fields()), {
    if (!identical(rv$tipo, "imagen")) return()
    cp <- template_fields()
    sources <- stats::setNames(lapply(cp, function(field)
      QuipuDocs:::.studio_effective_source(field, rv$studio_sources, names(rv$datos))), cp)
    state <- list(sources = sources, last_seq = isolate(rv$studio_last_seq),
      epoch = rv$studio_epoch)
    session$onFlushed(function()
      session$sendCustomMessage("quipu_studio_mapping_state", state), once = TRUE)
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
  load_server_module("mapping_values")
  load_server_module("document_settings")
  # Export snapshots
  studio_export_snapshot <- reactiveVal(NULL)
  observeEvent(input$studio_export_prepare, {
    request <- input$studio_export_prepare
    if (!identical(rv$tipo, "imagen") || !is.list(request) ||
        !is.character(request$token) || length(request$token) != 1L ||
        !is.character(request$purpose) || length(request$purpose) != 1L ||
        !request$purpose %in% c("design", "generate", "settings")) return()
    snapshot <- tryCatch({
      result <- list(token = request$token, purpose = request$purpose,
        elements = rv$elementos, template = rv$plantilla)
      if (request$purpose == "settings") result$mapping <- field_mapping()
      if (request$purpose == "generate") {
        result$data <- mapped_data()
        result$sample <- mapped_data(if (is.null(rv$datos)) NULL else 1L)
      }
      result
    }, error = identity)
    accepted <- !inherits(snapshot, "error")
    if (accepted) studio_export_snapshot(snapshot)
    token <- request$token
    session$onFlushed(function() session$sendCustomMessage(
      "quipu_studio_export_ready", list(token = token, accepted = accepted)),
      once = TRUE)
  })

  # Editor de certificados
  # A selected element is tracked by immutable ID, never by list position.
  # Only refresh the selector when its labels/IDs actually change. This avoids
  # unnecessary UI updates when dragging sliders or editing appearance.
  ultimas_etiquetas <- reactiveVal(NULL)
  observeEvent(rv$elementos, {
    els <- QuipuDocs:::.normalize_design_elements(rv$elementos)
    if (!identical(els, rv$elementos)) {
      rv$elementos <- els
      return()
    }
    ch <- field_labels(els)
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

  selected_element_index <- reactive(QuipuDocs:::.find_design_element_index(rv$elementos, rv$selected_element_id))

  observeEvent(input$el_sel, {
    id <- input$el_sel
    if (identical(id, "")) {
      rv$studio_deselected <- TRUE
      if (!is.null(rv$selected_element_id)) rv$selected_element_id <- NULL
    } else if (!is.null(QuipuDocs:::.find_design_element_index(rv$elementos, id))) {
      rv$studio_deselected <- FALSE
      if (!identical(rv$selected_element_id, id)) rv$selected_element_id <- id
    }
  })

  # Source controls follow the selected object.
  studio_field_context <- reactiveVal(list(id = NULL, fields = character(), type = NULL))
  observe({
    i <- selected_element_index()
    e <- if (is.null(i)) NULL else rv$elementos[[i]]
    context <- list(id = e$id %||% NULL,
      fields = QuipuDocs:::.studio_element_fields(e), type = e$type %||% NULL,
      source_column = e$source_column %||% NULL)
    if (!identical(context, isolate(studio_field_context())))
      studio_field_context(context)
  })

  output$studio_source_select <- renderUI({
    context <- studio_field_context()
    if (is.null(context$id)) return(NULL)
    fields <- context$fields
    cols <- names(rv$datos)
    if (context$type %in% c("qr", "image")) {
      chosen <- context$source_column
      if (is.null(chosen) && length(fields) == 1L)
        chosen <- QuipuDocs:::.studio_effective_source(
          fields[[1L]], isolate(rv$studio_sources), cols)
      if (is.null(chosen) || !chosen %in% cols) chosen <- ""
      choices <- c(stats::setNames("",
        t("ui.certificate.media_source_default")),
        stats::setNames(cols, cols))
      if (!is.null(context$source_column) && !context$source_column %in% cols)
        choices <- c(choices, stats::setNames(context$source_column,
          context$source_column))
      return(div(class = "qp-studio-source-item",
        `data-studio-object-id` = context$id,
        div(class = "qp-studio-sources-heading", icon("link"),
          t("ui.static.data_source")),
        if (length(fields))
          tags$div(class = "qp-studio-source-label",
            paste0("{{", paste(fields, collapse = ", "), "}}")),
        selectInput("studio_media_field", t("ui.certificate.value_from"),
          choices = choices,
          selected = chosen, width = "100%", selectize = FALSE)))
    }
    if (!length(fields))
      return(p(class = "text-muted small",
        t("ui.certificate.manual_text_hint")))
    options <- column_choices(cols)
    tagList(
      div(class = "qp-studio-sources-heading", icon("link"),
        if (identical(context$type, "text"))
          t("ui.certificate.dynamic_fields_in_text") else
          t("ui.static.data_source")),
      lapply(fields, function(field) {
        chosen <- QuipuDocs:::.studio_effective_source(
          field, isolate(rv$studio_sources), cols)
        if (!chosen %in% unname(options)) chosen <- SOURCE_MANUAL
        div(class = "qp-studio-source-item",
          tags$div(class = "qp-studio-source-label", paste0("{{", field, "}}")),
          selectInput(paste0("studio_src_", field), t("ui.certificate.value_from"),
                      choices = options,
                      selected = chosen, width = "100%", selectize = FALSE),
          conditionalPanel(sprintf("input[%s] == %s",
              as.character(jsonlite::toJSON(paste0("studio_src_", field), auto_unbox = TRUE)),
              as.character(jsonlite::toJSON(SOURCE_MANUAL, auto_unbox = TRUE))),
            textInput(paste0("studio_man_", field),
              t("ui.certificate.manual_value"),
              value = isolate(rv$studio_manuals[[field]]) %||% "", width = "100%")))
      }),
      if (length(fields) > 1L) p(class = "text-muted small",
        t("ui.certificate.shared_marker_hint")))
  })

  observeEvent(rv$selected_element_id, {
    # Keep the radio input backing conditionalPanel(el_sel) in sync with the
    # canvas, including deselect/reselect of the same object. Updating only
    # when rv$elementos changes leaves Properties blank until an object moves.
    current_id <- rv$selected_element_id %||% ""
    updateRadioButtons(session, "el_sel", selected = current_id)
    i <- selected_element_index(); S(i)
    e <- rv$elementos[[i]]
    # Prevent old controls from overwriting the newly selected element while
    # Shiny processes the update messages in this flush cycle.
    for (id in c("el_tipo", "el_texto", "el_x", "el_y", "el_tam", "el_ancho", "el_alto_texto",
                 "el_image_width", "el_image_height", "el_image_fit",
                 "el_qr_fondo", "el_color"))
      freezeReactiveValue(input, id)
    updateRadioButtons(session, "el_tipo", selected = e$type %||% "text")
    updateTextAreaInput(session, "el_texto", value = e$text)
    updateSliderInput(session, "el_x", value = e$x)
    updateSliderInput(session, "el_y", value = e$y)
    updateSliderInput(session, "el_tam", value = e$size)
    updateSliderInput(session, "el_ancho", value = e$text_width %||% 0)
    updateSliderInput(session, "el_alto_texto", value = e$text_height %||% 0)
    updateSliderInput(session, "el_image_width", value = e$image_width %||% 20)
    updateSliderInput(session, "el_image_height", value = e$image_height %||% 25)
    updateRadioButtons(session, "el_image_fit", selected = e$image_fit %||% "fit")
    updateRadioButtons(session, "el_qr_fondo", selected = e$qr_background %||% "white")
    session$sendCustomMessage("setColor", e$color)
  })

  # Apply one explicit field change from an actual user control event.
  # Programmatically refreshed slider values never write back into the model.
  observeEvent(input$studio_property_action, {
    action <- input$studio_property_action
    if (!identical(rv$tipo, "imagen") || !is.list(action) ||
        !is.character(action$id) || length(action$id) != 1L ||
        !is.character(action$field) || length(action$field) != 1L) return()
    index <- QuipuDocs:::.find_design_element_index(rv$elementos, action$id)
    accepted <- FALSE
    authoritative_state <- if (!is.null(index)) rv$elementos[[index]] else NULL
    nonce <- action$nonce
    if (replay_studio_ack(action$id, nonce)) return()
    on.exit(send_studio_ack("quipu_studio_model_ack",
      list(id = action$id, nonce = nonce,
        accepted = accepted, state = authoritative_state)), add = TRUE)
    if (is.null(index)) return()
    allowed <- c("type", "text", "x", "y", "size", "text_width",
                 "text_height", "image_width", "image_height",
                 "image_fit", "qr_background", "color", "source_column")
    if (!action$field %in% allowed) return()
    value <- action$value
    if (action$field %in% c("x", "y", "size", "text_width", "text_height",
                           "image_width", "image_height")) {
      if (!is.numeric(value) || length(value) != 1L || !is.finite(value)) return()
    } else if (!is.character(value) || length(value) != 1L || is.na(value)) return()
    if (identical(action$field, "source_column")) {
      if (!rv$elementos[[index]]$type %in% c("image", "qr") ||
          (nzchar(value) && !value %in% names(rv$datos))) return()
      value <- if (nzchar(value)) value else NULL
    }
    changes <- stats::setNames(list(value), action$field)
    if (identical(action$field, "type") && identical(value, "text"))
      changes["source_column"] <- list(NULL)
    updated <- tryCatch(QuipuDocs:::.update_design_element(
      rv$elementos, action$id, changes,
      expected_revision = action$base_revision), error = function(error) error)
    if (inherits(updated, "error")) return()
    rv$elementos <- updated
    authoritative_state <- updated[[index]]
    accepted <- TRUE
  })
  load_server_module("certificate_formatting")

  observeEvent(input$studio_action, {
    a <- input$studio_action
    if (!is.list(a)) return()
    accepted <- FALSE
    authoritative_state <- NULL
    # Confirm every geometry edit, including rejected revisions, so the
    # browser can retry without losing newer local changes.
    if (identical(a$kind, "move") || identical(a$kind, "resize")) {
      nonce <- a$nonce
      object_id <- a$id
      if (!is.null(nonce) && length(nonce) == 1L) {
        if (replay_studio_ack(object_id, nonce)) return()
        on.exit(send_studio_ack("quipu_studio_ack",
          list(nonce = nonce, id = object_id,
            accepted = accepted, state = authoritative_state)), add = TRUE)
      }
    }
    if (identical(a$kind, "deselect") && identical(rv$tipo, "imagen")) {
      rv$studio_deselected <- TRUE
      if (!is.null(rv$selected_element_id)) rv$selected_element_id <- NULL
      updateRadioButtons(session, "el_sel", selected = "")
      return()
    }
    if (!is.character(a$id) || length(a$id) != 1L) return()
    i <- QuipuDocs:::.find_design_element_index(rv$elementos, a$id)
    if (is.null(i) || !identical(rv$tipo, "imagen")) return()
    authoritative_state <- rv$elementos[[i]]
    if (identical(a$kind, "select")) {
      rv$studio_deselected <- FALSE
      if (!identical(rv$selected_element_id, a$id)) rv$selected_element_id <- a$id
      return()
    }
    changes <- QuipuDocs:::.studio_update_geometry(a, rv$elementos[[i]])
    if (is.null(changes)) return()
    rv$selected_element_id <- a$id
    updated <- tryCatch(QuipuDocs:::.update_design_element(
      rv$elementos, a$id, changes,
      expected_revision = a$base_revision), error = function(e) e)
    if (inherits(updated, "error")) {
      if (is.null(a$nonce)) notify_user(updated)
      return()
    }
    rv$elementos <- updated
    authoritative_state <- updated[[i]]
    if (!is.null(changes$x)) {
      updateSliderInput(session, "el_x", value = changes$x)
      updateSliderInput(session, "el_y", value = changes$y)
    }
    if (!is.null(changes$size)) updateSliderInput(session, "el_tam", value = changes$size)
    if (!is.null(changes$text_width)) {
      updateSliderInput(session, "el_ancho", value = changes$text_width)
      updateSliderInput(session, "el_alto_texto", value = changes$text_height)
    }
    if (!is.null(changes$image_width)) {
      updateSliderInput(session, "el_image_width", value = changes$image_width)
      updateSliderInput(session, "el_image_height", value = changes$image_height)
    }
    accepted <- TRUE
  })

  observeEvent(input$studio_sync_error, {
    if (identical(rv$tipo, "imagen"))
      notify_user(t("ui.certificate.edit_not_saved"))
  })

  # Acciones de los objetos del certificado
  load_server_module("certificate_objects")
  load_server_module("preview_values")
  load_server_module("pdf_settings")
  load_server_module("pdf_preview")
  load_server_module("certificate_preview")

  # Opciones de QR para plantillas Word
  load_server_module("word_qr_options")
  load_server_module("generation_summary")
  load_server_module("document_generation")

  # Descarga de un documento individual
  load_server_module("individual_downloads")

  # Journal formatting for complete manuscripts
  load_server_module("manuscript_formatting")

}

server
