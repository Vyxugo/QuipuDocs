# Selección de hojas de Excel y Google Sheets

hojas_catalogo <- reactiveVal(list(origen = NULL, clave = NULL,
                                    nombres = character(), mensaje = NULL))

hoja_clave_actual <- function() {
  if (identical(input$origen, "archivo")) {
    archivo <- input$archivo
    if (is.null(archivo) || !NROW(archivo)) return(NULL)
    return(paste(archivo$datapath[[1L]], archivo$name[[1L]], sep = "|"))
  }
  if (identical(input$origen, "google")) return(trimws(input$url %||% ""))
  NULL
}

# La selección de hoja usa nombres, no índices; detectarlos nunca carga la tabla.
observeEvent(list(input$archivo, input$origen), {
  if (!identical(input$origen, "archivo")) return()
  clave <- hoja_clave_actual()
  archivo <- input$archivo
  if (is.null(clave)) {
    hojas_catalogo(list(origen = "archivo", clave = NULL,
                        nombres = character(), mensaje = NULL))
    return()
  }
  extension <- tolower(tools::file_ext(archivo$name[[1L]]))
  if (!extension %in% c("xlsx", "xls", "xlsm")) {
    hojas_catalogo(list(origen = "archivo", clave = clave,
                        nombres = character(), mensaje = NULL))
    return()
  }
  resultado <- tryCatch(qp_hojas_excel(archivo$datapath[[1L]], archivo$name[[1L]]),
                        error = identity)
  hojas_catalogo(list(origen = "archivo", clave = clave,
    nombres = if (inherits(resultado, "error")) character() else resultado,
    mensaje = if (inherits(resultado, "error"))
      "No se pudieron detectar las hojas. Introduce un nombre o número manualmente." else NULL))
}, ignoreInit = FALSE)

# Evitar consultar Google mientras se escribe la URL: solo URL completas.
url_google_pausada <- shiny::debounce(reactive(trimws(input$url %||% "")), 800)
observeEvent(input$url, {
  if (identical(input$origen, "google")) {
    hojas_catalogo(list(origen = "google", clave = NULL,
                        nombres = character(), mensaje = NULL))
  }
}, ignoreInit = TRUE)

observeEvent(list(url_google_pausada(), google_token(), input$origen,
                  input$qp_actualizar_hojas), {
  if (!identical(input$origen, "google")) return()
  url <- url_google_pausada()
  if (!qp_url_hojas_google_valida(url)) return()
  token <- if (google_is_local()) google_token() else NULL
  resultado <- tryCatch(ch_google_list_sheets_auto(url, token), error = identity)
  if (inherits(resultado, "error")) {
    hojas_catalogo(list(origen = "google", clave = url,
      nombres = character(),
      mensaje = paste0(ch_google_error_message(resultado),
                       " Puedes indicar la hoja manualmente.")))
  } else {
    hojas_catalogo(list(origen = "google", clave = url,
      nombres = resultado$nombres, mensaje = NULL))
    if (isTRUE(resultado$authenticated)) {
      google_verified(TRUE)
      google_auth_required(FALSE)
      # La renovación de tokens se conserva en la misma ubicación local.
      try(ch_google_store_token(token), silent = TRUE)
    }
  }
}, ignoreInit = FALSE)

output$hojas_selector_ui <- renderUI({
  origen <- input$origen
  if (is.null(origen) || !origen %in% c("archivo", "google")) return(NULL)
  if (identical(origen, "archivo")) {
    archivo <- input$archivo
    if (is.null(archivo) || !NROW(archivo)) return(NULL)
    extension <- tolower(tools::file_ext(archivo$name[[1L]]))
    # CSV/TSV son de una sola tabla: no se muestra selector.
    if (!extension %in% c("xlsx", "xls", "xlsm")) return(NULL)
  }
  if (identical(origen, "google") &&
      !qp_url_hojas_google_valida(trimws(input$url %||% ""))) {
    return(tags$small(class = "qp-data-sheet-hint",
      icono_quipu("info"), " Enter a complete Google Sheets URL to detect tabs."))
  }
  catalogo <- hojas_catalogo()
  nombres <- if (identical(catalogo$origen, origen) &&
                 identical(catalogo$clave, hoja_clave_actual())) catalogo$nombres
             else character()
  if (length(nombres)) {
    return(div(class = "qp-sheet-selector",
      selectInput("hoja", "Sheet", choices = stats::setNames(nombres, nombres),
                  selected = nombres[[1L]], width = "100%"),
      tags$small(class = "qp-data-sheet-hint", icono_quipu("circle-check"),
                 " Sheet names detected automatically.")))
  }
  mensaje <- catalogo$mensaje %||% "Waiting for sheet names..."
  div(class = "qp-sheet-selector",
    textInput("hoja", "Sheet (name or number)", value = "1", width = "100%"),
    tags$small(class = "qp-data-sheet-hint", icono_quipu("info"), mensaje),
    if (identical(origen, "google"))
      actionButton("qp_actualizar_hojas", "Refresh sheet names",
                   class = "btn-outline-primary btn-sm"))
})
