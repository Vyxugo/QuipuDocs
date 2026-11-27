# Shared Shiny session helpers and language access

selected_sheet <- function() {
  h <- trimws(input$hoja %||% "")
  catalogo <- sheet_catalog()
  # Keep detected sheet names as text.
  if (identical(catalogo$source, input$origen) &&
      length(catalogo$names) && identical(catalogo$key, current_sheet_key())) {
    if (h %in% catalogo$names) return(h)
    return(catalogo$names[[1L]])
  }
  if (!nzchar(h)) return(1L)
  if (grepl("^[0-9]+$", h)) as.integer(h) else h
}
example_file_path <- function(f) {
  system.file("templates", f, package = "QuipuDocs", mustWork = TRUE)
}
field_labels <- function(els) {
  if (!length(els)) return(character())
  stats::setNames(vapply(els, function(e) e$id, character(1)),
                  vapply(seq_along(els), function(i) paste0(i, ". ", if (identical(els[[i]]$type, "qr")) "[QR] " else
                    if (identical(els[[i]]$type, "image")) paste0("[", t("ui.mapping.image"), "] ") else "", substr(gsub("\n", " ", els[[i]]$text), 1, 32)), character(1)))
}
current_language <- reactive({
  choice <- input$language %||% "en"
  if (is.character(choice) && length(choice) == 1L &&
      !is.na(choice) && choice %in% c("en", "es")) choice else "en"
})
session_language <- function() {
  tryCatch(current_language(), error = function(error) shiny::isolate(current_language()))
}
t <- function(key, ...) QuipuDocs::translate_quipu(key, language = session_language(), ...)
localize_error <- function(error) {
  if (inherits(error, "condition"))
    QuipuDocs::format_quipu_condition(error, language = session_language())
  else t("errors.unexpected")
}
notify_user <- function(message, type = "error") {
  shown <- if (inherits(message, "condition")) localize_error(message) else message
  showNotification(shown, type = type, duration = 8)
}

column_choices <- function(cols) {
  options <- c(SOURCE_MANUAL, SOURCE_TODAY, SOURCE_DATE, cols)
  stats::setNames(options, c(t("ui.mapping.manual"), t("ui.mapping.today"),
                             t("ui.mapping.calendar"), cols))
}

# A geometry/style change does not change the marker set. Keeping this
# separately avoids rebuilding Data controls and remapping Excel on every
# drag, resize, font change or QR background adjustment.
studio_fields <- reactiveVal(character())
observeEvent(rv$elementos, {
  fields <- unique(unlist(lapply(rv$elementos,
    function(e) extract_text_fields(e$text)), use.names = FALSE))
  fields <- setdiff(fields, .hidden_fields)
  if (!identical(fields, isolate(studio_fields()))) studio_fields(fields)
}, ignoreNULL = FALSE)
template_fields <- reactive({
  S(rv$plantilla)
  if (identical(rv$tipo, "word")) setdiff(rv$campos_word, .hidden_fields)
  else studio_fields()
})

set_template <- function(ruta, tipo) {
  if (tipo == "word") {
    cp <- tryCatch(get_template_fields(ruta), error = function(e) { notify_user(e); NULL })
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
  if (tipo == "word") refresh_field_editor()
}
