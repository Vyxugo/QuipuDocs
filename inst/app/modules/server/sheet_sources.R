# Excel and Google Sheets worksheet discovery

sheet_catalog <- reactiveVal(list(source = NULL, key = NULL,
                                    names = character(), message = NULL))

current_sheet_key <- function() {
  if (identical(input$origen, "archivo")) {
    archivo <- input$archivo
    if (is.null(archivo) || !NROW(archivo)) return(NULL)
    return(paste(archivo$datapath[[1L]], archivo$name[[1L]], sep = "|"))
  }
  if (identical(input$origen, "google")) return(trimws(input$url %||% ""))
  NULL
}
observeEvent(list(input$archivo, input$origen), {
  if (!identical(input$origen, "archivo")) return()
  clave <- current_sheet_key()
  archivo <- input$archivo
  if (is.null(clave)) {
    sheet_catalog(list(source = "archivo", key = NULL,
                        names = character(), message = NULL))
    return()
  }
  extension <- tolower(tools::file_ext(archivo$name[[1L]]))
  if (!extension %in% c("xlsx", "xls", "xlsm")) {
    sheet_catalog(list(source = "archivo", key = clave,
                        names = character(), message = NULL))
    return()
  }
  resultado <- tryCatch(list_excel_sheets(archivo$datapath[[1L]], archivo$name[[1L]]),
                        error = identity)
  sheet_catalog(list(source = "archivo", key = clave,
    names = if (inherits(resultado, "error")) character() else resultado,
    message = if (inherits(resultado, "error"))
      list(key = "ui.sheet.detect_failed") else NULL))
}, ignoreInit = FALSE)

# Defer Google requests until the full URL has been entered.
debounced_google_url <- shiny::debounce(reactive(trimws(input$url %||% "")), 800)
observeEvent(input$url, {
  if (identical(input$origen, "google")) {
    sheet_catalog(list(source = "google", key = NULL,
                        names = character(), message = NULL))
  }
}, ignoreInit = TRUE)

observeEvent(list(debounced_google_url(), google_token(), input$origen,
                  input$qp_actualizar_hojas), {
  if (!identical(input$origen, "google")) return()
  url <- debounced_google_url()
  if (!is_valid_google_sheets_url(url)) return()
  token <- if (google_is_local_session()) google_token() else NULL
  resultado <- tryCatch(google_list_sheets_auto(url, token), error = identity)
  if (inherits(resultado, "error")) {
    sheet_catalog(list(source = "google", key = url,
      names = character(),
      message = list(error = resultado)))
  } else {
    sheet_catalog(list(source = "google", key = url,
      names = resultado$names, message = NULL))
    if (isTRUE(resultado$authenticated)) {
      google_verified(TRUE)
      google_auth_required(FALSE)
      try(google_store_token(token), silent = TRUE)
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
    # CSV and TSV sources contain a single table and need no sheet selector.
    if (!extension %in% c("xlsx", "xls", "xlsm")) return(NULL)
  }
  if (identical(origen, "google") &&
      !is_valid_google_sheets_url(trimws(input$url %||% ""))) {
    return(tags$small(class = "qp-data-sheet-hint",
      quipu_icon("info"), t("ui.sheet.enter_url")))
  }
  catalogo <- sheet_catalog()
  nombres <- if (identical(catalogo$source, origen) &&
                 identical(catalogo$key, current_sheet_key())) catalogo$names
             else character()
  if (length(nombres)) {
    return(div(class = "qp-sheet-selector",
      selectInput("hoja", t("ui.sheet.label"), choices = stats::setNames(nombres, nombres),
                  selected = nombres[[1L]], width = "100%"),
      tags$small(class = "qp-data-sheet-hint", quipu_icon("circle-check"),
                 t("ui.sheet.detected"))))
  }
  mensaje <- if (is.list(catalogo$message) && !is.null(catalogo$message$key))
    t(catalogo$message$key)
  else if (is.list(catalogo$message) && !is.null(catalogo$message$error))
    paste0(localize_error(catalogo$message$error), " ", t("ui.sheet.manual_hint"))
  else t("ui.sheet.waiting")
  div(class = "qp-sheet-selector",
    textInput("hoja", t("ui.sheet.name_or_number"), value = "1", width = "100%"),
    tags$small(class = "qp-data-sheet-hint", quipu_icon("info"), mensaje),
    if (identical(origen, "google"))
      actionButton("qp_actualizar_hojas", t("ui.sheet.refresh"),
                   class = "btn-outline-primary btn-sm"))
})

# Keep sheet discovery active during the initial upload and UI refresh.
# Otherwise a hidden output may not update until the DATA tab is revisited.
outputOptions(output, "hojas_selector_ui", suspendWhenHidden = FALSE)
