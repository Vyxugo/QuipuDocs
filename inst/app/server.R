# -------------------------------------------------------------------------
# Chasqui-----------------------------------------------------------------
# -------------------------------------------------------------------------
#> open https://github.com/Vyxugo/chasqui
#> authors .:  Victor-Hugo Baldera Chapoñan and Flavio Lozano-Isla
#> date .: 2026-10-15
# -------------------------------------------------------------------------

# -------------------------------------------------------------------------
# packages --------------------------------------------------------------
# -------------------------------------------------------------------------


# app -------------------------------------------------------------------
# -------------------------------------------------------------------------


server <- function(input, output, session) {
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
  soffice_path <- reactiveVal(buscar_soffice())
  pdf_install_process <- reactiveVal(NULL)
  pdf_install_status <- reactiveVal(NULL)
  local_addin <- (session$request$REMOTE_ADDR %||% "") %in%
    c("127.0.0.1", "::1", "::ffff:127.0.0.1")
  preview_files <- new.env(parent = emptyenv())
  preview_files$docx <- NULL
  preview_files$pdf <- NULL
  preview_files$args <- NULL
  preview_files$revision <- 0L
  preview_files$old_files <- character()
  preview_dir <- tempfile("chasqui_preview_session_")
  dir.create(preview_dir)

  # Private cache per Shiny session, cleaned on disconnect.
  image_cache <- NULL
  obtener_cache_imagenes <- function() {
    if (is.null(image_cache)) {
      image_cache <<- crear_cache_imagenes()
      registrar_temporal(image_cache)
    }
    image_cache
  }

  # Files created for this session are removed after the browser disconnects.
  archivos_sesion <- character()
  registrar_temporal <- function(rutas) {
    archivos_sesion <<- c(archivos_sesion, rutas)
    invisible(rutas)
  }
  session$onSessionEnded(function() {
    unlink(unique(c(archivos_sesion, preview_dir)), recursive = TRUE, force = TRUE)
  })
  # Private PDF endpoint per Shiny session, never a public www/ asset.
  preview_pdf_url <- session$registerDataObj(
    "chasqui_preview_pdf", preview_files,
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

  # Word and image readers use a file suffix to identify the document format.
  # Shiny's `datapath` may not preserve the filename supplied by the user.
  guardar_subida <- function(subida, admitidas) {
    req(subida)
    ext <- tolower(tools::file_ext(subida$name))
    if (!ext %in% admitidas) {
      stop("Formato no admitido: ", subida$name, call. = FALSE)
    }
    destino <- tempfile("chasqui_plantilla_", fileext = paste0(".", ext))
    if (!file.copy(subida$datapath, destino)) {
      stop("No se pudo leer el archivo cargado.", call. = FALSE)
    }
    registrar_temporal(destino)
    destino
  }

  # -----------------------------------------------------------------------
  # HELPERS
  # -----------------------------------------------------------------------
  hoja_val <- function() {
    h <- trimws(input$hoja %||% "1")
    if (!nzchar(h)) 1 else if (grepl("^[0-9]+$", h)) as.integer(h) else h
  }
  ruta_ej <- function(f) {
    system.file("plantillas", f, package = "chasqui", mustWork = TRUE)
  }
  etiquetas <- function(els) {
    if (!length(els)) return(character())
    stats::setNames(vapply(els, function(e) e$id, character(1)),
                    vapply(seq_along(els), function(i) paste0(i, ". ", if (identical(els[[i]]$tipo, "qr")) "[QR] " else
                      if (identical(els[[i]]$tipo, "imagen")) "[Image] " else "", substr(gsub("\n", " ", els[[i]]$texto), 1, 32)), character(1)))
  }
  aviso <- function(msg, tipo = "error") showNotification(msg, type = tipo, duration = 8)
  opciones_col <- function(cols) c("— Type it by hand —" = MANUAL, "— Today's date (automatic) —" = HOY,
                                    "— Pick a date (calendar) —" = FECHA, stats::setNames(cols, cols))

  # A geometry/style change does not change the marker set. Keeping this
  # separately avoids rebuilding Data controls and remapping Excel on every
  # drag, resize, font change or QR background adjustment.
  studio_fields <- reactiveVal(character())
  observeEvent(rv$elementos, {
    fields <- unique(unlist(lapply(rv$elementos,
      function(e) campos_en_texto(e$texto)), use.names = FALSE))
    fields <- setdiff(fields, .oculto)
    if (!identical(fields, isolate(studio_fields()))) studio_fields(fields)
  }, ignoreNULL = FALSE)
  campos <- reactive({
    S(rv$plantilla)
    if (identical(rv$tipo, "word")) setdiff(rv$campos_word, .oculto)
    else studio_fields()
  })

  poner_plantilla <- function(ruta, tipo) {
    if (tipo == "word") {
      cp <- tryCatch(campos_plantilla(ruta), error = function(e) { aviso(paste("Could not read the Word file:", conditionMessage(e))); NULL })
      if (is.null(cp)) return(invisible())
      rv$campos_word <- cp
    }
    rv$render_import <- list()
    rv$fuente_render <- list()
    if (!identical(rv$plantilla, ruta) || !identical(rv$tipo, tipo)) {
      rv$studio_sources <- list()
      rv$studio_explicit <- character()
      rv$studio_manuals <- list()
      rv$studio_last_seq <- list()
      rv$studio_epoch <- rv$studio_epoch + 1L
      rv$studio_latest_field <- NULL
    }
    rv$plantilla <- ruta; rv$plantilla_orig <- ruta; rv$tipo <- tipo
    updateRadioButtons(session, "tipo", selected = tipo)
    if (tipo == "word") refrescar_edicion()
  }

  # -----------------------------------------------------------------------
  # DATA
  # -----------------------------------------------------------------------
  # Local desktop Google account. Saved accounts are used first; without one,
  # public Sheets can be read anonymously.
  # Restore this OS user's saved credential on each fresh local Shiny session;
  # never read a machine-local token in a hosted/multi-user Shiny session.
  google_token <- reactiveVal(NULL)
  google_busy <- reactiveVal(FALSE)
  google_error <- reactiveVal(NULL)
  google_auth_required <- reactiveVal(FALSE)
  google_loaded_private <- reactiveVal(FALSE)
  google_verified <- reactiveVal(FALSE)

  google_is_local <- function() {
    ch_google_local_browser(session$clientData$url_hostname)
  }
  observeEvent(session$clientData$url_hostname, {
    if (google_is_local()) {
      google_token(ch_google_read_token())
      # An RDS token on disk is not proof of an active Google connection.
      google_verified(FALSE)
    }
  }, once = TRUE)

  output$google_login_ui <- renderUI({
    token <- google_token()
    needed <- google_auth_required()
    error <- google_error()
    verified <- google_verified()
    if (!google_is_local()) {
      return(div(class = "ch-google-auth-info", role = "status",
        "Google sign-in is available in local Chasqui only. Public sheets require no sign-in."))
    }
    if (isTRUE(google_busy())) {
      return(div(class = "ch-google-auth-info", role = "status",
        icon("spinner"), " Sign in to Google in your browser."))
    }
    state <- ch_google_auth_status(token, verified = verified, required = needed)
    div(class = "ch-google-auth-info", role = "status",
      div(class = "ch-google-auth-line",
        switch(state,
          disconnected = tagList(icon("circle-user"), " Google not connected"),
          required = tagList(icon("lock"), " Google access needed"),
          saved = tagList(icon("circle-user"), " Google authorization saved"),
          access_problem = tagList(icon("triangle-exclamation"), " Google access not confirmed"),
          connected = tagList(span(class = "ch-google-connected",
            icon("circle-check"), " Google connected"))),
        div(class = "ch-google-auth-actions",
          # Never hide this button when disconnected. Public sheets still load
          # without authentication, and private ones may request it on demand.
          actionButton("google_connect",
            if (is.null(token)) "Connect with Google" else
              if (isTRUE(needed)) "Reconnect / change" else "Change account",
            class = if (is.null(token)) "btn btn-primary btn-sm" else "btn btn-outline-primary btn-sm"),
          actionButton("google_rstudio", "Use RStudio account",
            class = "btn btn-outline-secondary btn-sm",
            title = "Reuse a Google Sheets authorization already saved by RStudio"),
          if (!is.null(token)) actionButton("google_disconnect", "Disconnect",
            class = "btn btn-outline-secondary btn-sm"))),
      if (is.null(token)) tags$small(class = "ch-google-public-hint",
        "Public sheets load without sign-in."),
      if (!is.null(error)) div(class = "ch-google-auth-error", error))
  })

  observeEvent(input$google_connect, {
    if (!google_is_local()) return(aviso("Google sign-in requires local Chasqui."))
    if (isTRUE(google_busy())) return()
    google_error(NULL)
    google_busy(TRUE)
    # Paint the status before the local OAuth browser handshake. onFlushed()
    # is *outside* a reactive consumer: all reactive reads there need isolate().
    session$onFlushed(function() {
      on.exit(google_busy(FALSE), add = TRUE)
      if (session$isClosed()) return(invisible(NULL))
      result <- tryCatch(ch_google_authorize_interactive(),
                         error = identity, interrupt = identity)
      if (inherits(result, "interrupt")) {
        google_error("Google sign-in was interrupted. Choose Connect to retry.")
        return(invisible(NULL))
      }
      if (inherits(result, "error")) {
        google_error(paste("Google sign-in failed:", ch_google_clean_error(result)))
        return(invisible(NULL))
      }
      # Inspect the previous data source BEFORE changing authorization.
      had_private_data <- shiny::isolate(google_loaded_private())
      google_token(result)
      # OAuth completion confirms authorization, not successful Sheets access.
      google_verified(FALSE)
      google_auth_required(FALSE)
      google_error(NULL)
      # Account may have changed: do not display another account's private data.
      if (isTRUE(had_private_data)) rv$datos <- NULL
      google_loaded_private(FALSE)
      invisible(NULL)
    }, once = TRUE)
  })
  # This action is explicit, since the cached RStudio account may differ from
  # the account previously selected in Chasqui. No automatic cache adoption.
  observeEvent(input$google_rstudio, {
    if (!google_is_local()) return(aviso("Use the RStudio account only in local Chasqui."))
    if (isTRUE(google_busy())) return()
    google_error(NULL)
    google_busy(TRUE)
    session$onFlushed(function() {
      on.exit(google_busy(FALSE), add = TRUE)
      if (session$isClosed()) return(invisible(NULL))
      result <- tryCatch(ch_google_authorize_cached(),
                         error = identity, interrupt = identity)
      if (inherits(result, "interrupt")) {
        google_error("RStudio account selection was interrupted. Try again.")
        return(invisible(NULL))
      }
      if (inherits(result, "error")) {
        google_error(paste("Could not use the RStudio account:",
                           ch_google_clean_error(result)))
        return(invisible(NULL))
      }
      had_private_data <- shiny::isolate(google_loaded_private())
      google_token(result)
      # OAuth completion confirms authorization, not successful Sheets access.
      google_verified(FALSE)
      google_auth_required(FALSE)
      google_error(NULL)
      if (isTRUE(had_private_data)) rv$datos <- NULL
      google_loaded_private(FALSE)
      invisible(NULL)
    }, once = TRUE)
  })

  observeEvent(input$google_disconnect, {
    if (isTRUE(google_busy())) return()
    result <- tryCatch(ch_google_forget_token(), error = identity)
    if (inherits(result, "error")) {
      google_error(ch_google_clean_error(result))
      return(invisible(NULL))
    }
    # Clear the process-level googlesheets4 authorization as well as the file.
    # Even if the library-level reset fails, clear Chasqui's own credentials.
    try(googlesheets4::gs4_deauth(), silent = TRUE)
    google_token(NULL)
    google_verified(FALSE)
    google_auth_required(FALSE)
    google_error(NULL)
    # Clear data read with Google credentials; anonymous Sheets and uploaded
    # Excel are unaffected.
    if (isTRUE(google_loaded_private())) rv$datos <- NULL
    google_loaded_private(FALSE)
  })
  observeEvent(input$url, {
    google_auth_required(FALSE)
    google_error(NULL)
  }, ignoreInit = TRUE)

  cargar <- function() {
    google_loaded_private(FALSE)
    d <- switch(input$origen,
      archivo = { S(input$archivo); leer_datos(input$archivo$datapath, hoja = hoja_val(),
                                               nombre_archivo = input$archivo$name) },
      google = {
        # Prefer an explicitly saved account. Public sheets remain readable
        # without a token, and an access failure may fall back to anonymous.
        token <- if (google_is_local()) google_token() else NULL
        result <- ch_google_read_auto(input$url, hoja = hoja_val(), token = token)
        if (isTRUE(result$authenticated)) {
          google_verified(TRUE)
          google_loaded_private(TRUE)
          # The Token2.0 object may have refreshed itself during the request.
          # Persist it so reopening RStudio can reuse the refreshed token.
          saved <- tryCatch(ch_google_store_token(token), error = identity)
          if (inherits(saved, "error")) {
            google_error("Google connected, but the session could not be saved for next time.")
          }
        }
        result$data
      },
      pegar = datos_desde_texto(input$pegado),
      manual = { S(rv$manual); rv$manual })
    rv$datos <- d
    google_auth_required(FALSE)
  }
  # A new spreadsheet defines a new mapping generation. Late responses from
  # selectors belonging to the previous table must never change this table.
  observeEvent(rv$datos, {
    rv$studio_epoch <- rv$studio_epoch + 1L
    rv$studio_last_seq <- list()
  }, ignoreInit = TRUE)
  observeEvent(input$cargar, {
    # A failed reload must not silently leave a previous spreadsheet active.
    rv$datos <- NULL
    data_error(NULL)
    google_error(NULL)
    r <- tryCatch({
      withProgress(message = "Reading data...", cargar())
      NULL
    }, error = identity)
    if (inherits(r, "error")) {
      if (identical(input$origen, "google")) google_verified(FALSE)
      if (inherits(r, c("ch_google_signin_required", "ch_google_access_denied"))) {
        google_auth_required(TRUE)
        google_verified(FALSE)
        google_error(ch_google_error_message(r))
      } else if (identical(input$origen, "google")) {
        # One concise inline error, not a second red toast with raw ANSI codes.
        data_error(ch_google_error_message(r))
      } else {
        data_error(conditionMessage(r))
        aviso(conditionMessage(r))
      }
    }
    # Never navigate automatically. The user chooses when to open the editor.
  })
  # Switching data sources never silently keeps a previously loaded table.
  observeEvent(input$origen, {
    rv$datos <- NULL
    data_error(NULL)
    google_error(NULL)
    google_auth_required(FALSE)
    google_loaded_private(FALSE)
  }, ignoreInit = TRUE)
  observeEvent(input$archivo, {
    rv$datos <- NULL
    data_error(NULL)
  }, ignoreInit = TRUE)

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
  output$continuar_datos <- renderUI({
    if (is.null(rv$datos)) return(NULL)
    div(class = "ch-data-continue",
      actionButton("ir_plantilla", tagList("Continue to template ", icon("arrow-right")),
        class = "btn-primary btn-sm"))
  })
  output$datos_error <- renderUI({
    error <- data_error()
    if (is.null(error)) return(NULL)
    div(class = "ch-data-error", role = "alert", icon("triangle-exclamation"),
      " ", error)
  })
  output$tabla <- DT::renderDT({
    S(rv$datos)
    tabla <- rv$datos
    fotos <- attr(tabla, "chasqui_embedded_images")
    if (is.data.frame(fotos) && nrow(fotos)) {
      for (i in seq_len(nrow(fotos))) {
        fila <- fotos$data_row[[i]]
        col <- fotos$column[[i]]
        if (!is.na(fila) && col <= ncol(tabla) && is.na(tabla[[col]][[fila]]))
          tabla[[col]][[fila]] <- "[Embedded image]"
      }
    }
    DT::datatable(tabla, rownames = FALSE,
      options = list(pageLength = 10, scrollX = TRUE, scrollY = "54vh",
        scrollCollapse = TRUE, autoWidth = TRUE, dom = "tip",
        columnDefs = list(list(targets = "_all", className = "ch-data-cell"))))
  })
  output$msg_datos <- renderUI({
    if (is.null(rv$datos))
      return(div(class = "ch-data-empty", icon("table"),
        " No data yet. Choose a source and select Load data."))
    fotos <- attr(rv$datos, "chasqui_embedded_images")
    n_fotos <- if (is.data.frame(fotos) && "status" %in% names(fotos))
      sum(fotos$status == "available", na.rm = TRUE) else 0L
    div(class = "ch-data-summary", role = "status",
      div(class = "ch-data-metric", strong(nrow(rv$datos)), span("Rows")),
      div(class = "ch-data-metric", strong(ncol(rv$datos)), span("Columns")),
      div(class = "ch-data-metric", strong(n_fotos), span("Cell images")),
      span(class = "ch-data-loaded", icon("circle-check"), " Loaded"))
  })
  observeEvent(rv$datos, {
    n <- nrow(rv$datos)
    updateNumericInput(session, "fila_prev", max = n, value = 1)
    updateNumericInput(session, "fila_prev_word", max = n, value = 1)
    updateSelectizeInput(session, "el_campo", choices = unique(c(normalizar_nombre(names(rv$datos)), "hoy", "n")))
  })

  output$txt_cargar <- renderText(if (identical(input$origen, "manual")) "Use this table" else "Load data")

  # -----------------------------------------------------------------------
  # MANUAL TABLE
  # -----------------------------------------------------------------------
  tabla_vacia <- function(cols) {
    cols <- trimws(cols); cols <- cols[nzchar(cols)]
    if (!length(cols)) cols <- "name"
    d <- as.data.frame(matrix("", 1, length(cols)), stringsAsFactors = FALSE)
    names(d) <- cols
    d
  }
  nueva_manual <- function(d) { rv$manual <- d; rv$man_ver <- rv$man_ver + 1 }
  observeEvent(input$man_crear, nueva_manual(tabla_vacia(strsplit(input$man_cols %||% "", ",")[[1]])))
  observeEvent(input$man_campos, { S(rv$plantilla); nueva_manual(tabla_vacia(campos())) })
  observeEvent(input$man_fila_add, {
    d <- rv$manual
    if (is.null(d)) d <- tabla_vacia(strsplit(input$man_cols %||% "", ",")[[1]])
    d[nrow(d) + 1, ] <- ""
    nueva_manual(d)
  })
  observeEvent(input$man_fila_del, {
    d <- rv$manual; S(!is.null(d))
    sel <- input$tabla_manual_rows_selected
    if (length(sel)) d <- d[-sel, , drop = FALSE]
    if (!nrow(d)) d[1, ] <- ""
    rownames(d) <- NULL
    nueva_manual(d)
  })
  output$tabla_manual <- DT::renderDT({
    rv$man_ver
    d <- isolate(rv$manual)
    if (is.null(d)) d <- tabla_vacia(strsplit(isolate(input$man_cols) %||% "", ",")[[1]])
    DT::datatable(d, rownames = FALSE, editable = list(target = "cell"), selection = "multiple",
      options = list(pageLength = 10, scrollX = TRUE, scrollY = "54vh",
        scrollCollapse = TRUE, dom = "tp"))
  })
  observeEvent(input$tabla_manual_cell_edit, {
    S(rv$manual)
    rv$manual <- DT::editData(rv$manual, input$tabla_manual_cell_edit, rownames = FALSE)
    if (identical(input$origen, "manual")) rv$datos <- rv$manual
  })
  observeEvent(rv$man_ver, { if (identical(input$origen, "manual") && !is.null(rv$manual)) rv$datos <- rv$manual }, ignoreInit = TRUE)

  # -----------------------------------------------------------------------
  # TEMPLATE
  # -----------------------------------------------------------------------
  observeEvent(input$up_docx, {
    ruta <- tryCatch(guardar_subida(input$up_docx, "docx"), error = function(e) e)
    if (inherits(ruta, "error")) return(aviso(conditionMessage(ruta)))
    poner_plantilla(ruta, "word")
  })
  observeEvent(input$usar_oficio, { poner_plantilla(ruta_ej("oficio_invitacion.docx"), "word") })
  observeEvent(input$up_img, {
    ruta <- tryCatch(guardar_subida(input$up_img, c("png", "jpg", "jpeg")),
                    error = function(e) e)
    if (inherits(ruta, "error")) return(aviso(conditionMessage(ruta)))
    # Each uploaded background starts with its own layout, never the last one.
    rv$elementos <- list(diseno_imagen("{{name}}", 50, 50, 40,
                                       "#000000", "centro", "serif", TRUE))
    poner_plantilla(ruta, "imagen")
  })
  observeEvent(input$usar_cert, {
    rv$elementos <- leer_diseno(ruta_ej("certificado_diseno.json"))
    poner_plantilla(ruta_ej("certificado_fondo.png"), "imagen")
  })


  # -----------------------------------------------------------------------
  # EDIT WORD FIELDS
  # -----------------------------------------------------------------------
  refrescar_edicion <- function() {
    cp <- rv$campos_word
    updateSelectInput(session, "ed_campo", choices = cp)
    ps <- tryCatch(parrafos_docx(rv$plantilla), error = function(e) character())
    ps <- unique(trimws(ps[nzchar(trimws(ps)) & !grepl("{{", ps, fixed = TRUE)]))
    updateSelectizeInput(session, "ag_texto", choices = stats::setNames(ps, substr(ps, 1, 80)), selected = "")
  }
  editar <- function(...) {
    nuevo <- tempfile("plantilla_", fileext = ".docx")
    r <- tryCatch(editar_campos_docx(rv$plantilla, nuevo, ...), error = function(e) e)
    if (inherits(r, "error")) { aviso(conditionMessage(r)); return(NA_integer_) }
    registrar_temporal(r$salida)
    rv$plantilla <- r$salida
    rv$campos_word <- campos_plantilla(r$salida)
    refrescar_edicion()
    r$cambios
  }
  observeEvent(input$ed_renombrar, {
    S(rv$plantilla, identical(rv$tipo, "word"))
    viejo <- input$ed_campo %||% ""; nuevo <- normalizar_nombre(input$ed_nuevo %||% "")
    if (!nzchar(viejo)) return(aviso("Choose the field you want to rename."))
    if (!nzchar(nuevo)) return(aviso("Type the new name of the field."))
    if (nuevo %in% rv$campos_word) return(aviso("There is already a field with that name."))
    rv$heredar <- stats::setNames(list(list(sel = input[[paste0("map_", viejo)]], man = input[[paste0("man_", viejo)]])), nuevo)
    rv$render_import[[nuevo]] <- list(tipo = input[[paste0("render_", viejo)]] %||%
      tipo_inicial_campo(viejo, input[[paste0("map_", viejo)]]),
      fuente = input[[paste0("map_", viejo)]])
    if (!is.na(editar(renombrar = stats::setNames(nuevo, viejo)))) updateTextInput(session, "ed_nuevo", value = "")
  })
  observeEvent(input$ed_quitar, {
    S(rv$plantilla, identical(rv$tipo, "word"))
    viejo <- input$ed_campo %||% ""
    if (!nzchar(viejo)) return(aviso("Choose the field you want to remove."))
    editar(quitar = viejo)
  })
  observeEvent(input$ag_agregar, {
    S(rv$plantilla, identical(rv$tipo, "word"))
    txt <- input$ag_texto %||% ""; campo <- input$ag_campo %||% ""
    if (!nzchar(txt)) return(aviso("Choose or type the Word text that will become the field."))
    if (!nzchar(normalizar_nombre(campo))) return(aviso("Type the name of the new field."))
    n <- editar(agregar = list(buscar = txt, campo = campo))
    if (isTRUE(n == 0)) aviso("That text was not found in the Word file (copy it exactly, from a single paragraph).", "warning")
    else if (!is.na(n)) { updateTextInput(session, "ag_campo", value = ""); aviso(paste0("Done: ", n, " change(s)."), "message") }
  })
  observeEvent(input$ed_restaurar, {
    S(rv$plantilla_orig, identical(rv$tipo, "word"))
    rv$plantilla <- rv$plantilla_orig
    rv$campos_word <- campos_plantilla(rv$plantilla)
    refrescar_edicion()
  })
  output$dl_plantilla <- downloadHandler(
    filename = function() "edited_template.docx",
    content = function(file) { S(rv$plantilla); file.copy(rv$plantilla, file) })

  # -----------------------------------------------------------------------
  # FIELDS MAPPING
  # -----------------------------------------------------------------------
  tipo_inicial_campo <- function(campo, fuente, cols = names(rv$datos)) {
    # Preserve legacy qr_* templates as the initial choice, without forcing it.
    if (es_qr(campo)) return("qr")
    if (!is.null(fuente) && length(fuente) == 1L && fuente %in% cols &&
        !is.null(rv$datos)) {
      imagenes <- attr(rv$datos, "chasqui_embedded_images")
      if (is.data.frame(imagenes) && nrow(imagenes) &&
          any(imagenes$column == match(fuente, names(rv$datos)) &
              imagenes$status == "available")) return("image")
      contenido <- chasqui:::.detectar_contenido_columna(rv$datos[[fuente]])
      return(chasqui:::render_as_inicial(contenido))
    }
    if (identical(fuente, MANUAL)) {
      valor <- input[[paste0("man_", campo)]] %||% ""
      return(chasqui:::render_as_inicial(chasqui:::.detectar_contenido_columna(valor)))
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
      chasqui:::normalizar_render_as(elegido)
    }, character(1L)), cp)
  })
  # Inspect marker context once per template, not for every image request.
  ubicaciones_imagenes <- reactive({
    if (!identical(rv$tipo, "word") || is.null(rv$plantilla)) return(list())
    tryCatch(chasqui:::.ubicaciones_campos_word(rv$plantilla),
             error = function(e) list())
  })
  mapping_ui <- reactive({
    if (is.null(rv$plantilla)) return(p(class = "text-muted", "Choose a template."))
    cp <- campos()
    if (!length(cp)) return(p(class = "text-muted", "The template has no {{...}} fields yet."))
    cols <- names(rv$datos)
    ch <- opciones_col(cols)
    auto <- tryCatch(if (identical(rv$tipo, "imagen"))
      chasqui:::.studio_sugerencias(cp, cols) else mapeo_automatico(cp, cols),
      error = function(e) list())
    tagList(lapply(cp, function(x) {
      tryCatch({
        prev <- isolate(input[[paste0("map_", x)]])
        h <- isolate(rv$heredar[[x]])
        sel <- if (identical(rv$tipo, "imagen"))
          chasqui:::.studio_fuente_efectiva(x, isolate(rv$studio_sources), cols)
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
    mapping_ui()
  })
  output$studio_mapeo <- renderUI({
    if (!identical(rv$tipo, "imagen")) return(NULL)
    mapping_ui()
  })
  # Mapping inputs must exist even when their accordion is collapsed.
  outputOptions(output, "studio_mapeo", suspendWhenHidden = FALSE)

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
    next_sources <- chasqui:::.studio_fuentes_iniciales(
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
      if (chasqui:::.studio_fuente_valida(field, source, available, names(rv$datos))) {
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
      acknowledged_source <- chasqui:::.studio_fuente_efectiva(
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
      chasqui:::.studio_fuente_efectiva(field, rv$studio_sources, names(rv$datos))), cp)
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

  # On source changes, refresh the initial suggestion without opening popups.
  # A manually selected type remains unchanged while the source is unchanged.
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
        chasqui:::.studio_fuente_efectiva(x, rv$studio_sources, names(rv$datos))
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

  # -----------------------------------------------------------------------
  # FINAL TABLE
  # -----------------------------------------------------------------------
  datos_map <- function(filas = NULL) {
    d <- rv$datos
    if (!is.null(d) && !is.null(filas)) d <- chasqui:::.filtrar_datos_imagenes(d, filas)
    mapear_datos(d, campos(), mapeo())
  }

  observeEvent(input$up_config, {
    cfg <- tryCatch(leer_config(input$up_config$datapath), error = function(e) { aviso(paste("Could not read the settings file:", conditionMessage(e))); NULL })
    if (is.null(cfg)) return()
    if (length(cfg$elementos) && identical(rv$tipo, "imagen")) {
      rv$selected_element_id <- NULL
      rv$elementos <- chasqui:::.normalizar_elementos_diseno(cfg$elementos)
    }
    cols <- names(rv$datos)
    rv$render_import <- list()
    for (x in intersect(names(cfg$mapeo), campos())) {
      m <- cfg$mapeo[[x]]
      es_col <- identical(m$origen, "columna") && isTRUE(m$valor %in% cols)
      fuente <- if (es_col) m$valor else if (identical(m$origen, "hoy")) HOY else MANUAL
      # An old settings file without render_as retains the qr_* convention.
      tipo <- tryCatch(if (!is.null(m$render_as)) chasqui:::normalizar_render_as(m$render_as)
        else tipo_inicial_campo(x, fuente), error = function(e) "text")
      rv$render_import[[x]] <- list(tipo = tipo, fuente = fuente,
                                    image_fit = m$image_fit %||% "fit",
                                    image_width_cm = m$image_width_cm %||% 5,
                                    preserve_shape_border = isTRUE(m$preserve_shape_border))
      updateSelectInput(session, paste0("map_", x), selected = fuente)
      updateSelectInput(session, paste0("render_", x), selected = tipo)
      updateSelectInput(session, paste0("image_fit_", x), selected = m$image_fit %||% "fit")
      updateCheckboxInput(session, paste0("image_border_", x),
                          value = isTRUE(m$preserve_shape_border))
      updateNumericInput(session, paste0("image_width_", x), value = m$image_width_cm %||% 5)
      if (identical(m$origen, "manual")) updateTextInput(session, paste0("man_", x), value = m$valor %||% "")
    }
    if (identical(rv$tipo, "imagen")) {
      imported <- list()
      manual_values <- rv$studio_manuals
      for (field in intersect(names(cfg$mapeo), campos())) {
        mapping <- cfg$mapeo[[field]]
        imported[[field]] <- if (identical(mapping$origen, "columna") &&
          mapping$valor %in% names(rv$datos)) mapping$valor
        else if (identical(mapping$origen, "hoy")) HOY else MANUAL
        if (identical(mapping$origen, "manual"))
          manual_values[[field]] <- mapping$valor %||% ""
      }
      rv$studio_explicit <- union(rv$studio_explicit, names(imported))
      rv$studio_latest_field <- NULL
      rv$studio_sources <- utils::modifyList(rv$studio_sources, imported)
      rv$studio_manuals <- manual_values
    }
    aviso("Settings loaded.", "message")
  })
  output$dl_config <- downloadHandler(
    filename = function() "chasqui_settings.json",
    content = function(file) guardar_config(mapeo(), rv$elementos, file))

  output$studio_dl_config <- downloadHandler(
    filename = function() "chasqui_settings.json",
    content = function(file) guardar_config(mapeo(), rv$elementos, file))
  observeEvent(input$studio_up_config, {
    cfg <- tryCatch(leer_config(input$studio_up_config$datapath),
      error = function(e) {aviso(conditionMessage(e)); NULL})
    if (is.null(cfg)) return()
    if (length(cfg$elementos) && identical(rv$tipo, "imagen")) {
      rv$selected_element_id <- NULL
      rv$elementos <- chasqui:::.normalizar_elementos_diseno(cfg$elementos)
    }
    cols <- names(rv$datos)
    for (x in intersect(names(cfg$mapeo), campos())) {
      m <- cfg$mapeo[[x]]
      source <- if (identical(m$origen, "columna") && m$valor %in% cols)
        m$valor else if (identical(m$origen, "hoy")) HOY else MANUAL
      updateSelectInput(session, paste0("map_", x), selected = source)
      if (identical(source, MANUAL))
        updateTextInput(session, paste0("man_", x), value = m$valor %||% "")
    }
    if (identical(rv$tipo, "imagen")) {
      imported <- list()
      manual_values <- rv$studio_manuals
      for (field in intersect(names(cfg$mapeo), campos())) {
        mapping <- cfg$mapeo[[field]]
        imported[[field]] <- if (identical(mapping$origen, "columna") &&
          mapping$valor %in% names(rv$datos)) mapping$valor
        else if (identical(mapping$origen, "hoy")) HOY else MANUAL
        if (identical(mapping$origen, "manual"))
          manual_values[[field]] <- mapping$valor %||% ""
      }
      rv$studio_explicit <- union(rv$studio_explicit, names(imported))
      rv$studio_latest_field <- NULL
      rv$studio_sources <- utils::modifyList(rv$studio_sources, imported)
      rv$studio_manuals <- manual_values
    }
    aviso("Settings loaded.", "message")
  })

  # -----------------------------------------------------------------------
  # IMAGE DESIGNER
  # -----------------------------------------------------------------------
  # A selected element is tracked by immutable ID, never by list position.
  # Only refresh the selector when its labels/IDs actually change. This avoids
  # unnecessary UI updates when dragging sliders or editing appearance.
  ultimas_etiquetas <- reactiveVal(NULL)
  observeEvent(rv$elementos, {
    els <- chasqui:::.normalizar_elementos_diseno(rv$elementos)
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

  elegido <- reactive(chasqui:::.indice_elemento_diseno(rv$elementos, rv$selected_element_id))

  observeEvent(input$el_sel, {
    id <- input$el_sel
    if (identical(id, "")) {
      rv$studio_deselected <- TRUE
      if (!is.null(rv$selected_element_id)) rv$selected_element_id <- NULL
    } else if (!is.null(chasqui:::.indice_elemento_diseno(rv$elementos, id))) {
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
      fields = chasqui:::.studio_campos_objeto(e), type = e$tipo %||% NULL)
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
        chosen <- chasqui:::.studio_fuente_efectiva(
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
    i <- chasqui:::.indice_elemento_diseno(rv$elementos, a$id)
    if (is.null(i) || !rv$elementos[[i]]$tipo %in% c("qr", "imagen")) return()
    rv$elementos <- chasqui:::.actualizar_elemento_diseno(rv$elementos,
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
      actualizado <- tryCatch(chasqui:::.actualizar_elemento_diseno(
        rv$elementos, rv$selected_element_id, cambios), error = function(e) e)
      if (inherits(actualizado, "error")) aviso(conditionMessage(actualizado))
      else rv$elementos <- actualizado
    }
  }, ignoreInit = TRUE)

  # Contextual toolbar edits only the selected text object by immutable ID.
  # Never use stale Shiny controls to overwrite a newer toolbar action.
  observeEvent(input$studio_format_action, {
    a <- input$studio_format_action
    if (!identical(rv$tipo, "imagen") || !is.list(a) ||
        !is.character(a$id) || length(a$id) != 1L) return()
    i <- chasqui:::.indice_elemento_diseno(rv$elementos, a$id)
    if (is.null(i)) return()
    change <- chasqui:::.studio_formato_seguro(rv$elementos[[i]], a$field, a$value)
    if (is.null(change)) return()
    updated <- tryCatch(chasqui:::.actualizar_elemento_diseno(
      rv$elementos, a$id, change), error = function(e) e)
    if (inherits(updated, "error")) { aviso(conditionMessage(updated)); return() }
    if (!identical(rv$elementos, updated)) rv$elementos <- updated
  })

  # Inline editing is restricted to completely manual text. Mixed/dynamic
  # objects remain editable through Properties, never through the rendered row.
  observeEvent(input$studio_text_action, {
    a <- input$studio_text_action
    if (!identical(rv$tipo, "imagen") || !is.list(a) ||
        !is.character(a$id) || length(a$id) != 1L) return()
    id <- a$id
    nonce <- a$nonce
    i <- chasqui:::.indice_elemento_diseno(rv$elementos, id)
    previous <- if (is.null(i)) NULL else rv$elementos[[i]]
    validated <- chasqui:::.studio_texto_directo(previous, a$text)
    accepted <- !is.null(validated)
    if (accepted) {
      updated <- tryCatch(chasqui:::.actualizar_elemento_diseno(
        rv$elementos, id, list(texto = validated)), error = function(e) e)
      accepted <- !inherits(updated, "error")
      if (accepted) {
        if (!identical(rv$elementos, updated)) rv$elementos <- updated
        if (identical(rv$selected_element_id, id)) {
          freezeReactiveValue(input, "el_texto")
          updateTextAreaInput(session, "el_texto", value = validated)
        }
      }
    }
    # Capture values before the flush callback: no reactive reads there.
    result <- list(id = id, nonce = nonce, accepted = accepted,
      text = if (accepted) validated else previous$texto %||% "")
    session$onFlushed(function()
      session$sendCustomMessage("chasqui_studio_text_ack", result), once = TRUE)
  })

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
    i <- chasqui:::.indice_elemento_diseno(rv$elementos, a$id)
    if (is.null(i) || !identical(rv$tipo, "imagen")) return()
    if (identical(a$kind, "select")) {
      rv$studio_deselected <- FALSE
      if (!identical(rv$selected_element_id, a$id)) rv$selected_element_id <- a$id
      return()
    }
    changes <- chasqui:::.studio_geometria(a, rv$elementos[[i]])
    if (is.null(changes)) return()
    rv$selected_element_id <- a$id
    updated <- tryCatch(chasqui:::.actualizar_elemento_diseno(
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

  agregar_elemento <- function(elemento) {
    rv$selected_element_id <- elemento$id
    rv$elementos <- c(rv$elementos, list(elemento))
  }
  observeEvent(input$el_add, {
    agregar_elemento(diseno_imagen("New text", 50, 50, 24))
  })
  observeEvent(input$el_add_qr, {
    agregar_elemento(diseno_imagen("{{enlace}}", 85, 80, 110, tipo = "qr"))
  })
  observeEvent(input$el_add_image, {
    agregar_elemento(diseno_imagen("{{imagen}}", 75, 50,
      tipo = "imagen", image_width = 20, image_height = 25))
  })
  observeEvent(input$el_duplicate, {
    i <- elegido(); S(i)
    nuevos <- chasqui:::.duplicar_elemento_diseno(rv$elementos, rv$selected_element_id)
    rv$selected_element_id <- nuevos[[i + 1L]]$id
    rv$elementos <- nuevos
  })
  observeEvent(input$el_del, {
    i <- elegido(); S(i)
    nuevos <- chasqui:::.eliminar_elemento_diseno(rv$elementos, rv$selected_element_id)
    rv$selected_element_id <- if (length(nuevos)) nuevos[[min(i, length(nuevos))]]$id else NULL
    rv$elementos <- nuevos
  })
  observeEvent(input$el_insertar, {
    i <- elegido(); S(i, input$el_campo)
    marcador <- paste0("{{", input$el_campo, "}}")
    # Image and QR use a single field; Text may deliberately combine fields.
    contenido <- if (identical(rv$elementos[[i]]$tipo, "texto"))
      paste0(rv$elementos[[i]]$texto, marcador) else marcador
    updateTextAreaInput(session, "el_texto", value = contenido)
  })
  observeEvent(input$up_diseno, {
    r <- tryCatch({
      nuevos <- leer_diseno(input$up_diseno$datapath)
      rv$selected_element_id <- NULL
      rv$elementos <- nuevos
      NULL
    }, error = function(e) conditionMessage(e))
    if (!is.null(r)) aviso(paste("Could not read the design:", r))
  })
  output$dl_diseno <- downloadHandler(
    filename = function() "chasqui_design.json",
    content = function(file) guardar_diseno(rv$elementos, file, basename(rv$plantilla %||% "")))

  # -----------------------------------------------------------------------
  # PREVIEW
  # -----------------------------------------------------------------------
  fila_sel <- reactive({
    n <- if (is.null(rv$datos)) 1 else nrow(rv$datos)
    row <- if (identical(rv$tipo, "word")) input$fila_prev_word else input$fila_prev
    max(1, min(n, row %||% 1))
  })
  valores_base <- reactive({
    S(rv$plantilla)
    f <- fila_sel()
    v <- tryCatch(valores_fila(datos_map(if (is.null(rv$datos)) NULL else f), 1), error = function(e) {
      aviso(paste("Some values could not be read:", conditionMessage(e)), "warning"); list()
    })
    v$n <- as.character(f)
    v
  })
  valores_vista <- reactive(valores_base())

  # An empty manually entered field is unassigned. A mapped, empty DATA CELL
  # is different: it remains assigned and renders as an empty/missing value.
  campos_preview_libres <- reactive({
    mm <- mapeo()
    names(mm)[vapply(mm, function(m) {
      identical(m$origen, "manual") &&
        !nzchar(trimws(as.character(m$valor %||% "")))
    }, logical(1))]
  })
  # One preview mode: the real document converted to PDF by LibreOffice.
  output$vista_ui <- renderUI({
    if (!identical(rv$tipo, "word")) return(NULL)
    if (!nzchar(soffice_path())) {
      installing <- !is.null(pdf_install_process())
      return(div(class = "ch-word-pdf-setup",
        h5("PDF preview requires LibreOffice"),
        p(if (installing) "Configuring PDF engine. This can take a few minutes."
          else "Chasqui uses LibreOffice to preserve Word layout in the PDF preview."),
        if (!installing && .Platform$OS.type == "windows" && local_addin &&
            nzchar(Sys.which("winget")))
          actionButton("ch_pdf_setup", "Configure PDF engine", class = "btn-primary btn-sm"),
        if (!installing && (!local_addin || !nzchar(Sys.which("winget")) ||
                            !is.null(pdf_install_status())))
          tags$a(href = "https://www.libreoffice.org/download/download-libreoffice/",
                 target = "_blank", rel = "noopener noreferrer", "Install LibreOffice"),
        if (!installing)
          actionButton("ch_pdf_check", "Detect existing installation", class = "btn-outline-secondary btn-sm"),
        if (!is.null(pdf_install_status()))
          p(class = "small", pdf_install_status())))
    }
    if (is.null(rv$plantilla))
      return(p(class = "ch-word-pdf-setup", "Choose a Word template to preview the PDF."))
    tagList(
      div(id = "chasqui_preview_status", class = "small", hidden = "hidden", role = "alert"),
      div(id = "chasqui_preview_busy", hidden = "hidden", role = "status", "Updating PDF preview..."),
      tags$iframe(id = "chasqui_pdf_viewer", title = "Word document PDF preview",
                  class = "chasqui-pdf-viewer"))
  })
  observeEvent(input$ch_pdf_check, {
    path <- buscar_soffice()
    if (nzchar(path)) {
      soffice_path(path)
      pdf_install_status(NULL)
    } else {
      pdf_install_status("LibreOffice was not found. Configure it here or install it from libreoffice.org.")
    }
  })
  observeEvent(input$ch_pdf_setup, {
    req(local_addin, .Platform$OS.type == "windows", nzchar(Sys.which("winget")))
    showModal(modalDialog(
      title = "Configure the PDF preview engine",
      p("Chasqui will use Windows Package Manager (WinGet) to download and install LibreOffice."),
      p("The download is large, requires Internet, and Windows may request administrator permission."),
      p("Confirming also accepts the WinGet source and LibreOffice package agreements."),
      footer = tagList(modalButton("Cancel"),
        actionButton("ch_pdf_install_confirm", "Install LibreOffice", class = "btn-primary")),
      easyClose = TRUE))
  })
  observeEvent(input$ch_pdf_install_confirm, {
    removeModal()
    req(local_addin, .Platform$OS.type == "windows", !nzchar(soffice_path()),
        is.null(pdf_install_process()))
    winget <- unname(Sys.which("winget"))
    if (!nzchar(winget)) return()
    args <- c("install", "--id", "TheDocumentFoundation.LibreOffice",
              "--exact", "--source", "winget", "--silent",
              "--accept-package-agreements", "--accept-source-agreements",
              "--disable-interactivity", "--no-upgrade")
    proc <- tryCatch(processx::process$new(winget, args, stdout = "|", stderr = "|",
                    cleanup = TRUE, windows_hide_window = TRUE), error = identity)
    if (inherits(proc, "error")) {
      pdf_install_status(paste("Unable to start WinGet:", conditionMessage(proc)))
    } else {
      pdf_install_status("Installing LibreOffice using WinGet...")
      pdf_install_process(proc)
    }
  })
  observe({
    proc <- pdf_install_process()
    req(proc)
    invalidateLater(1000, session)
    # Drain subprocess pipes to avoid blocking the installer.
    try(proc$read_output_lines(), silent = TRUE)
    try(proc$read_error_lines(), silent = TRUE)
    if (proc$is_alive()) return()
    exit_status <- proc$get_exit_status()
    path <- buscar_soffice()
    pdf_install_process(NULL)
    if (nzchar(path)) {
      soffice_path(path)
      pdf_install_status(NULL)
      showNotification("PDF preview is ready.", type = "message")
    } else {
      pdf_install_status(paste0("WinGet did not complete the LibreOffice setup (exit code ",
                                exit_status %||% "unknown", "). You can retry or install it from libreoffice.org."))
    }
  })
  preview_row_label <- reactive({
    S(rv$plantilla)
    if (is.null(rv$datos)) "No data table: using manual values."
    else paste0("/ ", nrow(rv$datos))
  })
  output$pie_vista <- renderText(preview_row_label())
  output$pie_vista_word <- renderText(paste0("/ ", if (is.null(rv$datos)) 1L else nrow(rv$datos)))

  # Generate a DOCX for one row, then render that file to a session-private PDF.
  # Reuse the result when nothing has changed; batch generation stays separate.
  vista_args <- debounce(reactive(list(
    tpl = rv$plantilla, v = valores_vista(), qr = input$qr_cm %||% 3,
    fondo = input$qr_fondo %||% "white", color = input$qr_color %||% "#000000",
    borde = input$qr_borde %||% "match", render_as = render_as_campos(),
    image_options = image_options_campos(), unassigned = campos_preview_libres()
  )), 700)
  observe({
    S(identical(rv$tipo, "word"), rv$plantilla)
    req(nzchar(soffice_path()))
    a <- vista_args()
    tipo <- a$render_as
    tipo[names(tipo) %in% a$unassigned] <- "text"
    a$render_as <- tipo

    # Re-send the same URL when switching back from Certificate; JS will
    # avoid reloading an already mounted iframe with unchanged content.
    cached <- identical(preview_files$args, a) && !is.null(preview_files$pdf) &&
      file.exists(preview_files$pdf)
    revision <- preview_files$revision + if (cached) 0L else 1L
    candidate <- file.path(preview_dir, paste0("document-", revision, ".docx"))
    candidate_pdf <- file.path(preview_dir, paste0("document-", revision, ".pdf"))
    msg <- if (cached) {
      list(mode = "pdf", url = paste0(preview_pdf_url,
        if (grepl("?", preview_pdf_url, fixed = TRUE)) "&" else "?", "rev=", revision))
    } else tryCatch({
      rellenar_docx(a$tpl, a$v, candidate, qr_tam_cm = a$qr,
        qr_fondo = a$fondo, qr_color = a$color, qr_borde = a$borde,
        render_as = a$render_as, image_options = a$image_options,
        image_cache_dir = if (any(a$render_as == "image")) obtener_cache_imagenes() else NULL,
        allow_local_images = FALSE, preserve_unassigned = a$unassigned)
      pdf <- suppressWarnings(docx_a_pdf(candidate, preview_dir))
      if (length(pdf) != 1L || !file.exists(pdf) ||
          !isTRUE(file.info(pdf)$size > 0))
        stop("LibreOffice did not produce a valid PDF preview.")

      # Publish only a complete PDF; the previous document remains visible
      # until the native viewer switches to the new revision.
      previous <- c(preview_files$docx, preview_files$pdf)
      preview_files$docx <- candidate
      preview_files$pdf <- pdf[[1L]]
      preview_files$args <- a
      preview_files$revision <- revision
      preview_files$old_files <- c(preview_files$old_files, previous)
      if (length(preview_files$old_files) > 4L) {
        unlink(utils::head(preview_files$old_files, -4L))
        preview_files$old_files <- utils::tail(preview_files$old_files, 4L)
      }
      uri <- paste0(preview_pdf_url,
                    if (grepl("?", preview_pdf_url, fixed = TRUE)) "&" else "?",
                    "rev=", revision)
      list(mode = "pdf", url = uri)
    }, error = function(e) {
      # Never erase a valid prior preview because one conversion failed.
      unlink(c(candidate, candidate_pdf))
      list(error = conditionMessage(e))
    })
    session$onFlushed(function() {
      if (!is.null(msg$error))
        session$sendCustomMessage("chasqui_preview_error", msg)
      else session$sendCustomMessage("chasqui_preview_load", msg)
    }, once = TRUE)
  })

  # -----------------------------------------------------------------------
  # PREVIEW IMAGE
  # -----------------------------------------------------------------------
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
      studio_bg_data <<- tryCatch(chasqui:::.studio_background(snapshot$path),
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
        object <- tryCatch(chasqui:::.studio_objeto(el, v, bg$width, bg$height,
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
      object$font <- chasqui:::.fuente_im(el$fuente)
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

  # -----------------------------------------------------------------------
  # GENERATE
  # -----------------------------------------------------------------------
  observeEvent(rv$tipo, {
    if (identical(rv$tipo, "word")) {
      updateCheckboxGroupInput(session, "formatos", choices = c("Word (.docx)" = "docx", "PDF" = "pdf"), selected = "docx")
    } else {
      updateCheckboxGroupInput(session, "formatos", choices = c("PNG image" = "png", "PDF" = "pdf"), selected = "pdf")
    }
  })
  qr_ubicaciones <- reactive({
    req(rv$plantilla, identical(rv$tipo, "word"))
    tryCatch(chasqui:::.ubicaciones_qr_plantilla(rv$plantilla,
                                     campos_qr = names(render_as_campos())[render_as_campos() == "qr"]),
             error = function(e) {
      # An unsupported/corrupt file must not silently hide the legacy size
      # control. Actual generation still validates the document separately.
      list(en_forma = FALSE, fuera_forma = TRUE)
    })
  })
  # QR controls existed in the server but were not mounted in the Word UI.
  # Expose them only when a Word field is actually configured as a QR code.
  output$word_qr_options <- renderUI({
    if (!identical(rv$tipo, "word") || !any(render_as_campos() == "qr")) return(NULL)
    bslib::accordion(open = FALSE, id = "acc_word_qr",
      bslib::accordion_panel("QR size & appearance", uiOutput("qr_cm_ui")))
  })
  output$qr_cm_ui <- renderUI({
    if (!identical(rv$tipo, "word") || !any(render_as_campos() == "qr")) return(NULL)
    ubicaciones <- qr_ubicaciones()
    tagList(
      if (isTRUE(ubicaciones$fuera_forma)) numericInput(
        "qr_cm", "QR size outside shapes (cm)", isolate(input$qr_cm) %||% 3,
        min = 1, max = 10, step = 0.5, width = "220px"),
      if (isTRUE(ubicaciones$en_forma)) helpText(
        "QR codes inside Word shapes use the shape size automatically (including the quiet zone)."),
      selectInput("qr_fondo", "QR background",
                  choices = c("White (recommended)" = "white",
                              "Transparent (light background only)" = "transparent"),
                  selected = isolate(input$qr_fondo) %||% "white"),
      textInput("qr_color", "QR color (hex)",
                value = isolate(input$qr_color) %||% "#000000",
                placeholder = "#000000"),
      if (isTRUE(ubicaciones$en_forma)) selectInput(
        "qr_borde", "QR shape border",
        choices = c("Match QR background (default)" = "match",
                    "Keep template border and fill" = "template",
                    "No border" = "none"),
        selected = isolate(input$qr_borde) %||% "match"),
      helpText("Dark QR colors scan best. The white QR background includes a four-module quiet zone.")
    )
  })
  output$image_cm_ui <- renderUI(NULL)  # Sizing is configured per field above.
  n_docs <- reactive({ S(rv$plantilla); nrow(datos_map()) })
  output$resumen_gen <- renderUI({
    if (is.null(rv$plantilla)) return(NULL)
    n <- n_docs()
    note <- if (identical(rv$tipo, "imagen") && !is.null(rv$datos) &&
        nrow(rv$datos) > 1L && n == 1L)
      " No spreadsheet column is currently mapped; only one document will be generated."
    else ""
    p(class = "small", paste0(
      if (isTRUE(input$prueba) && n > 1) paste0("Test mode: 1 document will be created (the table has ", n, ".")
      else paste0("Documents to create: ", n, "."), note))
  })

  # Invalidate generated artifacts whenever their source or options change.
  # Keep the old file on disk until session cleanup, but do not offer it for
  # download after an edit (the previous data may no longer be current).
  observeEvent(list(rv$datos, rv$plantilla, rv$campos_word, rv$elementos,
                    mapeo(), render_as_campos(), image_options_campos(),
                    input$formatos, input$patron, input$prueba,
                    input$qr_cm, input$qr_fondo, input$qr_color,
                    input$qr_borde), {
    rv$resultado <- NULL
  }, ignoreInit = TRUE)

  observeEvent(input$generar, {
    if (is.null(rv$plantilla)) return(aviso("Choose a template first."))
    if (!length(input$formatos)) return(aviso("Choose at least one format."))
    datos <- tryCatch(datos_map(if (isTRUE(input$prueba)) 1 else NULL), error = function(e) e)
    if (inherits(datos, "error")) return(aviso(conditionMessage(datos)))
    patron <- if (nzchar(trimws(input$patron %||% ""))) input$patron else NULL
    dir <- tempfile("chasqui_salida_")
    registrar_temporal(c(dir, paste0(dir, ".zip")))
    res <- NULL
    withProgress(message = "Generating documents...", value = 0, {
      res <- tryCatch(
        generar_lote(datos, rv$plantilla, dir, formatos = input$formatos, patron_nombre = patron,
                     elementos = rv$elementos, progreso = function(i, n) incProgress(1 / (n + 1)), comprimir = TRUE,
                     qr_tam_cm = input$qr_cm %||% 3,
                     qr_fondo = input$qr_fondo %||% "white",
                     qr_color = input$qr_color %||% "#000000",
                     qr_borde = input$qr_borde %||% "match",
                     render_as = render_as_campos(),
                     image_options = image_options_campos(),
                     image_width_cm = 5,
                     image_height_cm = NULL,
                     image_cache_dir = if (any(render_as_campos() == "image") ||
                       (identical(rv$tipo, "imagen") && any(vapply(rv$elementos,
                         function(e) identical(e$tipo, "imagen"), logical(1)))))
                       obtener_cache_imagenes() else NULL,
                     allow_local_images = FALSE),
        error = function(e) e)
    })
    if (inherits(res, "error")) return(aviso(conditionMessage(res)))
    rv$resultado <- res
  })
  output$log <- renderText({
    r <- rv$resultado
    if (is.null(r)) return("The result will appear here.")
    out <- paste0("Files created: ", length(r$archivos))
    if (length(r$avisos)) out <- c(out, "", paste("Warning:", r$avisos))
    if (nrow(r$errores)) out <- c(out, "", "Errors:", paste0("  row ", r$errores$fila, ": ", r$errores$mensaje))
    if (!nrow(r$errores) && !length(r$avisos)) out <- c(out, "Everything went fine.")
    paste(out, collapse = "\n")
  })
  output$archivos <- renderTable({
    S(rv$resultado, length(rv$resultado$archivos))
    data.frame(File = basename(rv$resultado$archivos), Type = toupper(tools::file_ext(rv$resultado$archivos)))
  })
  output$dl_zip <- downloadHandler(
    filename = function() "chasqui_documents.zip",
    content = function(file) { S(rv$resultado$zip); file.copy(rv$resultado$zip, file) })

  # -----------------------------------------------------------------------
  # DOWNLOAD THE PREVIEW DOCUMENT
  # -----------------------------------------------------------------------
  output$dl_uno <- downloadHandler(
    filename = function() {
      v <- valores_base(); cp <- campos()
      base <- if (length(cp) && nzchar(v[[cp[1]]] %||% "")) v[[cp[1]]] else "document"
      paste0(limpiar_nombre(base), ".", formato_uno())
    },
    content = function(file) {
      S(rv$plantilla)
      v <- valores_base()
      # `indices` preserves the selected row number when processing one record.
      if (!length(v)) v <- list(campo = "")
      res <- generar_uno(rv$plantilla, v, formatos = formato_uno(),
                         elementos = rv$elementos, patron_nombre = "doc",
                         indices = fila_sel(), qr_tam_cm = input$qr_cm %||% 3,
                         qr_fondo = input$qr_fondo %||% "white",
                         qr_color = input$qr_color %||% "#000000",
                         qr_borde = input$qr_borde %||% "match",
                         render_as = render_as_campos(),
                         image_options = image_options_campos(),
                         image_width_cm = 5,
                         image_height_cm = NULL,
                         image_cache_dir = if (any(render_as_campos() == "image") ||
                       (identical(rv$tipo, "imagen") && any(vapply(rv$elementos,
                         function(e) identical(e$tipo, "imagen"), logical(1)))))
                       obtener_cache_imagenes() else NULL,
                         allow_local_images = FALSE)
      on.exit(unlink(res$dir, recursive = TRUE, force = TRUE), add = TRUE)
      if (length(res$archivos)) {
        if (!file.copy(res$archivos[1], file, overwrite = TRUE)) {
          stop("No se pudo copiar el documento generado.", call. = FALSE)
        }
      } else stop(paste(res$errores$mensaje, res$avisos), call. = FALSE)
    })
  formato_uno <- function() {
    f <- input$formatos
    if (!length(f)) if (identical(rv$tipo, "word")) "docx" else "pdf" else f[1]
  }
  limpiar_nombre <- function(x) {
    x <- gsub("[\\\\/:*?\"<>|\r\n\t]+", " ", x); x <- gsub("\\s+", "_", trimws(x))
    if (!nzchar(x)) "document" else substr(x, 1, 80)
  }
}

server

# -------------------------------------------------------------------------
# Chasqui end code---------------------------------------------------------
# -------------------------------------------------------------------------
