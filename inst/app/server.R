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
                       render_import = list(), fuente_render = list())
  S <- req
  hay_lo <- nzchar(buscar_soffice())
  # The optional viewer's third-party code must be bundled locally. Never
  # send private DOCX contents to an online office-preview service.
  recursos_visual <- c("jszip.min.js", "docx-preview.min.js")
  hay_visual <- all(file.exists(file.path(
    system.file("app", "www", package = "chasqui"), "vendor", recursos_visual)))
  preview_files <- new.env(parent = emptyenv())
  preview_files$docx <- NULL
  preview_files$pdf <- NULL
  preview_files$args <- NULL
  preview_files$revision <- 0L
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
  # Document endpoints are bound to THIS Shiny session, never to public www/.
  # An opaque Shiny session token controls access; disable browser caching.
  preview_endpoint <- function(formato) session$registerDataObj(
    paste0("chasqui_preview_", formato), preview_files,
    function(data, req) {
      path <- data[[formato]]
      if (is.null(path) || !file.exists(path))
        return(list(status = 404L, headers = list("Cache-Control" = "no-store"),
                    body = "Preview is not available."))
      size <- file.info(path)$size
      if (!is.finite(size) || size > 60 * 1024^2)
        return(list(status = 413L, headers = list(), body = "Preview file is too large."))
      tipo <- if (identical(formato, "pdf")) "application/pdf" else
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
      list(status = 200L, headers = list("Content-Type" = tipo,
             "Cache-Control" = "no-store", "X-Content-Type-Options" = "nosniff"),
           body = readBin(path, what = "raw", n = size))
    })
  preview_docx_url <- preview_endpoint("docx")
  preview_pdf_url <- preview_endpoint("pdf")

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
    stats::setNames(as.character(seq_along(els)),
                    vapply(seq_along(els), function(i) paste0(i, ". ", if (identical(els[[i]]$tipo, "qr")) "[QR] " else "", substr(gsub("\n", " ", els[[i]]$texto), 1, 32)), character(1)))
  }
  aviso <- function(msg, tipo = "error") showNotification(msg, type = tipo, duration = 8)
  opciones_col <- function(cols) c("— Type it by hand —" = MANUAL, "— Today's date (automatic) —" = HOY,
                                    "— Pick a date (calendar) —" = FECHA, stats::setNames(cols, cols))

  campos <- reactive({
    S(rv$plantilla)
    cp <- if (identical(rv$tipo, "word")) rv$campos_word
          else unique(unlist(lapply(rv$elementos, function(e) campos_en_texto(e$texto))))
    setdiff(cp, .oculto)
  })

  poner_plantilla <- function(ruta, tipo) {
    if (tipo == "word") {
      cp <- tryCatch(campos_plantilla(ruta), error = function(e) { aviso(paste("Could not read the Word file:", conditionMessage(e))); NULL })
      if (is.null(cp)) return(invisible())
      rv$campos_word <- cp
    }
    rv$render_import <- list()
    rv$fuente_render <- list()
    rv$plantilla <- ruta; rv$plantilla_orig <- ruta; rv$tipo <- tipo
    updateRadioButtons(session, "tipo", selected = tipo)
    if (tipo == "word") refrescar_edicion()
  }

  # -----------------------------------------------------------------------
  # DATA
  # -----------------------------------------------------------------------
  cargar <- function() {
    d <- switch(input$origen,
      archivo = { S(input$archivo); leer_datos(input$archivo$datapath, hoja = hoja_val(),
                                               nombre_archivo = input$archivo$name) },
      google  = {
        # Supported Sheets workflow: ordinary cell values (including direct
        # HTTPS image URLs). Never activate the experimental native-image
        # Apps Script bridge from a Shiny session.
        leer_datos(input$url, hoja = hoja_val(), privada = isTRUE(input$privada))
      },
      pegar   = datos_desde_texto(input$pegado),
      manual  = { S(rv$manual); rv$manual })
    rv$datos <- d
  }
  observeEvent(input$cargar, {
    # A failed reload must not silently leave a previous spreadsheet active.
    rv$datos <- NULL
    r <- tryCatch({ withProgress(message = "Reading data...", cargar()); NULL }, error = function(e) conditionMessage(e))
    if (!is.null(r)) aviso(r) else updateTabsetPanel(session, "nav", selected = "template")
  })
  # Switching data sources never silently keeps a previously loaded table.
  observeEvent(input$origen, { rv$datos <- NULL }, ignoreInit = TRUE)
  observeEvent(input$archivo, { rv$datos <- NULL }, ignoreInit = TRUE)

  observeEvent(input$ej_oficios, {
    rv$datos <- leer_datos(ruta_ej("datos_ejemplo.xlsx"), hoja = "oficios")
    poner_plantilla(ruta_ej("oficio_invitacion.docx"), "word")
    updateTabsetPanel(session, "nav", selected = "template")
  })
  observeEvent(input$ej_certs, {
    rv$datos <- leer_datos(ruta_ej("datos_ejemplo.xlsx"), hoja = "certificados")
    rv$elementos <- leer_diseno(ruta_ej("certificado_diseno.json"))
    poner_plantilla(ruta_ej("certificado_fondo.png"), "imagen")
    updateTabsetPanel(session, "nav", selected = "template")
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
                  options = list(pageLength = 6, scrollX = TRUE, dom = "tip"))
  })
  output$msg_datos <- renderUI({
    if (is.null(rv$datos)) return(p(class = "text-muted", "No data loaded yet (optional)."))
    fotos <- attr(rv$datos, "chasqui_embedded_images")
    n_fotos <- if (is.data.frame(fotos)) sum(fotos$status == "available") else 0L
    tagList(p(strong(nrow(rv$datos)), " rows · ", strong(ncol(rv$datos)),
              " columns: ", paste(names(rv$datos), collapse = ", ")),
            if (n_fotos > 0L) p(class = "text-muted",
              paste0(n_fotos, " embedded cell image(s) detected. ",
                     "These pictures can be mapped to Word Image fields.")))
  })
  observeEvent(rv$datos, {
    n <- nrow(rv$datos)
    updateNumericInput(session, "fila_prev", max = n, value = 1)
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
                  options = list(pageLength = 10, scrollX = TRUE, dom = "tp"))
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
  output$mapeo <- renderUI({
    if (is.null(rv$plantilla)) return(p(class = "text-muted", "Choose a template."))
    cp <- campos()
    if (!length(cp)) return(p(class = "text-muted", "The template has no {{...}} fields yet."))
    cols <- isolate(names(rv$datos))
    ch <- opciones_col(cols)
    auto <- tryCatch(mapeo_automatico(cp, cols), error = function(e) list())
    tagList(lapply(cp, function(x) {
      tryCatch({
        prev <- isolate(input[[paste0("map_", x)]])
        h <- isolate(rv$heredar[[x]])
        sel <- if (!is.null(prev) && prev %in% ch) prev else if (!is.null(h) && isTRUE(h$sel %in% ch)) h$sel else (auto[[x]] %||% MANUAL)
        man <- isolate(input[[paste0("man_", x)]]) %||% h$man %||% ""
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
                        selected = sel, width = "100%"),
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
                    "Preserve shape border", value = isTRUE(borde_forma)),
                  p(class = "text-muted small mb-1",
                    "Inside a Word shape: keeps its original dimensions; border off by default.")),
                if (fuera_forma) tagList(
                  numericInput(paste0("image_width_", x), "Image width outside shapes (cm)",
                    value = ancho_foto, min = 0.2, max = 100,
                    step = 0.5, width = "220px"),
                  p(class = "text-muted small mb-1",
                    "Original aspect ratio; height calculated automatically. Automatically constrained by the Word page and margins.")),
                p(class = "text-muted small mb-1",
                  "HTTPS image URL or Excel in-cell image."))),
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

  observeEvent(rv$datos, {
    cp <- campos(); cols <- names(rv$datos)
    ch <- opciones_col(cols); auto <- tryCatch(mapeo_automatico(cp, cols), error = function(e) list())
    for (x in cp) tryCatch({
      prev <- input[[paste0("map_", x)]]
      conserva <- !is.null(prev) && (prev %in% c(cols, HOY, FECHA) || (identical(prev, MANUAL) && nzchar(input[[paste0("man_", x)]] %||% "")))
      updateSelectInput(session, paste0("map_", x), choices = ch, selected = if (conserva) prev else (auto[[x]] %||% MANUAL))
    }, error = function(e) NULL)
  }, ignoreNULL = FALSE)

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
      o <- input[[paste0("map_", x)]] %||% MANUAL
      m <- if (identical(o, MANUAL)) list(origen = "manual", valor = input[[paste0("man_", x)]] %||% "")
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
    if (length(cfg$elementos) && identical(rv$tipo, "imagen")) rv$elementos <- cfg$elementos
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
    aviso("Settings loaded.", "message")
  })
  output$dl_config <- downloadHandler(
    filename = function() "chasqui_settings.json",
    content = function(file) guardar_config(mapeo(), rv$elementos, file))

  # -----------------------------------------------------------------------
  # IMAGE DESIGNER
  # -----------------------------------------------------------------------
  observeEvent(rv$elementos, {
    sel <- input$el_sel
    ch <- etiquetas(rv$elementos)
    if (!length(ch)) ch <- c("(no elements yet)" = "0")
    if (is.null(sel) || !sel %in% ch) sel <- ch[[1]]
    updateRadioButtons(session, "el_sel", choices = ch, selected = sel)
  }, ignoreNULL = FALSE)

  elegido <- reactive({
    i <- suppressWarnings(as.integer(input$el_sel %||% ""))
    if (is.na(i) || i < 1 || i > length(rv$elementos)) return(NULL)
    i
  })

  observeEvent(input$el_sel, {
    i <- elegido(); S(i)
    e <- rv$elementos[[i]]
    updateRadioButtons(session, "el_tipo", selected = e$tipo %||% "texto")
    updateTextAreaInput(session, "el_texto", value = e$texto)
    updateSliderInput(session, "el_x", value = e$x)
    updateSliderInput(session, "el_y", value = e$y)
    updateSliderInput(session, "el_tam", value = e$tam)
    updateSliderInput(session, "el_ancho", value = e$ancho %||% 0)
    updateRadioButtons(session, "el_alin", selected = e$alineacion)
    updateSelectizeInput(session, "el_fuente", choices = unique(c("serif", "sans", "mono", e$fuente)), selected = e$fuente)
    updateCheckboxInput(session, "el_negrita", value = isTRUE(e$negrita))
    updateCheckboxInput(session, "el_cursiva", value = isTRUE(e$cursiva))
    session$sendCustomMessage("setColor", e$color)
  })

  observeEvent(list(input$el_tipo, input$el_texto, input$el_x, input$el_y, input$el_tam, input$el_ancho, input$el_color,
                    input$el_alin, input$el_fuente, input$el_negrita, input$el_cursiva), {
    i <- elegido(); S(i)
    e <- rv$elementos[[i]]
    nuevo <- e
    nuevo$tipo <- input$el_tipo %||% e$tipo %||% "texto"
    nuevo$texto <- input$el_texto %||% e$texto
    nuevo$x <- input$el_x %||% e$x; nuevo$y <- input$el_y %||% e$y
    nuevo$tam <- input$el_tam %||% e$tam; nuevo$ancho <- input$el_ancho %||% 0
    nuevo$color <- input$el_color %||% e$color
    nuevo$alineacion <- input$el_alin %||% e$alineacion
    nuevo$fuente <- input$el_fuente %||% e$fuente
    nuevo$negrita <- isTRUE(input$el_negrita); nuevo$cursiva <- isTRUE(input$el_cursiva)
    if (!isTRUE(all.equal(nuevo, e))) rv$elementos[[i]] <- nuevo
  }, ignoreInit = TRUE)

  observeEvent(input$clic_pct, {
    i <- elegido(); S(i)
    x <- max(0, min(100, round(input$clic_pct$x * 2) / 2)); y <- max(0, min(100, round(input$clic_pct$y * 2) / 2))
    rv$elementos[[i]]$x <- x; rv$elementos[[i]]$y <- y
    updateSliderInput(session, "el_x", value = x)
    updateSliderInput(session, "el_y", value = y)
  })
  observeEvent(input$el_add, {
    rv$elementos[[length(rv$elementos) + 1]] <- diseno_imagen("New text", 50, 50, 24)
    updateRadioButtons(session, "el_sel", choices = etiquetas(rv$elementos), selected = as.character(length(rv$elementos)))
  })
  observeEvent(input$el_add_qr, {
    rv$elementos[[length(rv$elementos) + 1]] <- diseno_imagen("{{enlace}}", 85, 80, 110, tipo = "qr")
    updateRadioButtons(session, "el_sel", choices = etiquetas(rv$elementos), selected = as.character(length(rv$elementos)))
  })
  observeEvent(input$el_del, {
    i <- elegido(); S(i)
    rv$elementos[[i]] <- NULL
  })
  observeEvent(input$el_insertar, {
    S(input$el_campo)
    updateTextAreaInput(session, "el_texto", value = paste0(input$el_texto, "{{", input$el_campo, "}}"))
  })
  observeEvent(input$up_diseno, {
    r <- tryCatch({ rv$elementos <- leer_diseno(input$up_diseno$datapath); NULL }, error = function(e) conditionMessage(e))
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
    max(1, min(n, input$fila_prev %||% 1))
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
  output$modo_vista_ui <- renderUI({
    if (!identical(rv$tipo, "word")) return(NULL)
    ch <- c(if (hay_visual) c("Visual (Word document)" = "visual"),
            if (hay_lo) c("PDF (all pages)" = "pdf"),
            c("Quick (text only)" = "rapida"))
    prev <- isolate(input$modo_vista)
    radioButtons("modo_vista", NULL, ch,
      selected = if (!is.null(prev) && prev %in% ch) prev else ch[[1L]],
      inline = TRUE)
  })
  output$vista_ui <- renderUI({
    if (is.null(rv$plantilla)) return(p(class = "text-muted", "Choose a template to preview your document."))
    if (identical(rv$tipo, "imagen"))
      return(div(p(class = "text-muted small", "Click on the image to move the selected element."),
                 imageOutput("vista", height = "auto")))
    modo <- input$modo_vista %||% (if (hay_visual) "visual" else if (hay_lo) "pdf" else "rapida")
    if (identical(modo, "visual") && hay_visual)
      return(tagList(
        p(class = "text-muted small mb-2", "Browser rendering can differ from Microsoft Word for complex shapes."),
        div(class = "chasqui-preview-toolbar",
          tags$button(type = "button", id = "chasqui_zoom_out", class = "btn btn-outline-secondary btn-sm", "−"),
          tags$span(id = "chasqui_zoom_label", "100%"),
          tags$button(type = "button", id = "chasqui_zoom_in", class = "btn btn-outline-secondary btn-sm", "+")),
        div(id = "chasqui_preview_status", class = "text-muted small", "Preparing document..."),
        div(id = "chasqui_docx_viewer", class = "chasqui-docx-viewer")))
    if (identical(modo, "pdf") && hay_lo)
      return(tagList(
        p(class = "text-muted small mb-2", "PDF rendering uses LibreOffice and may differ from Microsoft Word."),
        div(id = "chasqui_preview_status", class = "text-muted small", "Preparing pages..."),
        tags$iframe(id = "chasqui_pdf_viewer", title = "Word PDF preview",
                    class = "chasqui-pdf-viewer")))
    tagList(
      p(class = "text-muted small mb-2",
        "Quick preview is schematic: images, shapes and page layout are not drawn."),
      htmlOutput("vista_html"))
  })
  output$pie_vista <- renderText({
    S(rv$plantilla)
    if (is.null(rv$datos)) "No data table: showing the values typed by hand."
    else paste0("Showing row ", fila_sel(), " of ", nrow(rv$datos), ".")
  })

  output$vista_html <- renderUI({
    S(identical(rv$tipo, "word"), rv$plantilla)
    tryCatch(HTML(vista_html_docx(rv$plantilla, valores_vista(),
                     render_as = render_as_campos(),
                     image_options = image_options_campos(),
                     preserve_unassigned = campos_preview_libres())),
             error = function(e) p(class = "text-danger",
               "Could not draw the quick view: ", conditionMessage(e)))
  })

  # Generate a REAL DOCX for exactly one row. Reuse the result when switching
  # view modes, zooming or navigating. Never touch the batch generation path.
  vista_args <- debounce(reactive(list(
    tpl = rv$plantilla, v = valores_vista(), qr = input$qr_cm %||% 3,
    fondo = input$qr_fondo %||% "white", color = input$qr_color %||% "#000000",
    borde = input$qr_borde %||% "match", render_as = render_as_campos(),
    image_options = image_options_campos(), unassigned = campos_preview_libres()
  )), 700)
  observe({
    S(identical(rv$tipo, "word"), rv$plantilla)
    modo <- input$modo_vista %||% (if (hay_visual) "visual" else if (hay_lo) "pdf" else "rapida")
    if (!modo %in% c("visual", "pdf") ||
        (identical(modo, "visual") && !hay_visual) ||
        (identical(modo, "pdf") && !hay_lo)) return()
    a <- vista_args()
    tipo <- a$render_as
    tipo[names(tipo) %in% a$unassigned] <- "text"
    a$render_as <- tipo
    msg <- tryCatch({
      if (!identical(preview_files$args, a) || is.null(preview_files$docx) ||
          !file.exists(preview_files$docx)) {
        # Failed regeneration must not display stale data from a prior row.
        preview_files$docx <- NULL
        preview_files$pdf <- NULL
        old_pdf <- file.path(preview_dir, "document.pdf")
        if (file.exists(old_pdf)) unlink(old_pdf)
        candidate <- file.path(preview_dir, "document.docx")
        if (file.exists(candidate)) unlink(candidate)
        rellenar_docx(a$tpl, a$v, candidate, qr_tam_cm = a$qr,
          qr_fondo = a$fondo, qr_color = a$color, qr_borde = a$borde,
          render_as = a$render_as, image_options = a$image_options,
          image_cache_dir = if (any(a$render_as == "image")) obtener_cache_imagenes() else NULL,
          allow_local_images = FALSE, preserve_unassigned = a$unassigned)
        preview_files$docx <- candidate
        preview_files$args <- a
        preview_files$revision <- preview_files$revision + 1L
      }
      if (identical(modo, "pdf") &&
          (is.null(preview_files$pdf) || !file.exists(preview_files$pdf))) {
        pdf <- suppressWarnings(docx_a_pdf(preview_files$docx, preview_dir))
        if (length(pdf) != 1L || !file.exists(pdf))
          stop("The document could not be converted to PDF.")
        preview_files$pdf <- pdf[[1L]]
      }
      uri <- if (identical(modo, "pdf")) preview_pdf_url else preview_docx_url
      uri <- paste0(uri, if (grepl("?", uri, fixed = TRUE)) "&" else "?",
                    "rev=", preview_files$revision)
      list(mode = modo, url = uri)
    }, error = function(e) list(error = conditionMessage(e)))
    session$onFlushed(function() {
      if (!is.null(msg$error)) session$sendCustomMessage("chasqui_preview_error", msg)
      else session$sendCustomMessage("chasqui_preview_load", msg)
    }, once = TRUE)
  })

  # -----------------------------------------------------------------------
  # PREVIEW IMAGE
  # -----------------------------------------------------------------------
  elementos_d <- debounce(reactive(rv$elementos), 350)
  output$vista <- renderImage({
    S(identical(rv$tipo, "imagen"), rv$plantilla)
    els <- elementos_d()
    v <- valores_vista()
    for (cp in setdiff(unique(unlist(lapply(els, function(e) campos_en_texto(e$texto)))), c("hoy", "n")))
      if (is.null(v[[cp]]) || !nzchar(v[[cp]])) v[[cp]] <- paste0("{{", cp, "}}")
    img <- renderizar_imagen(rv$plantilla, els, v, ancho_salida = 1100)
    f <- tempfile(fileext = ".png"); magick::image_write(img, f)
    list(src = f, contentType = "image/png", alt = "Preview", width = "100%")
  }, deleteFile = TRUE)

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
  output$estado_lo <- renderUI({
    if (identical(rv$tipo, "word") && !hay_lo)
      p(class = "small text-danger", "LibreOffice not found: you can only create Word files. For PDF and the exact preview install it (free) from libreoffice.org.")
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
    p(class = "small", if (isTRUE(input$prueba) && n > 1) paste0("Test mode: 1 document will be created (the table has ", n, ").")
                       else paste0("Documents to create: ", n, "."))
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
                     image_cache_dir = if (any(render_as_campos() == "image")) obtener_cache_imagenes() else NULL,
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
                         image_cache_dir = if (any(render_as_campos() == "image")) obtener_cache_imagenes() else NULL,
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
