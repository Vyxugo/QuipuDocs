# Funciones auxiliares de la sesión

hoja_val <- function() {
  h <- trimws(input$hoja %||% "")
  catalogo <- hojas_catalogo()
  # Un nombre de pestaña puede ser numérico (por ejemplo, "2026" o "1").
  # Mantenerlo como texto cuando proviene del selector detectado.
  if (identical(catalogo$origen, input$origen) &&
      length(catalogo$nombres) && identical(catalogo$clave, hoja_clave_actual())) {
    if (h %in% catalogo$nombres) return(h)
    return(catalogo$nombres[[1L]])
  }
  if (!nzchar(h)) return(1L)
  if (grepl("^[0-9]+$", h)) as.integer(h) else h
}
ruta_ej <- function(f) {
  system.file("plantillas", f, package = "quipu", mustWork = TRUE)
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
