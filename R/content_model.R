# =========================================================
# CHASQUI - CONTENT MODEL
# Phase 2: Text / QR code / Image
# =========================================================

#' Normalize a render type
#'
#' @param x Character value.
#' @return One of "text", "qr", or "image".
#' @keywords internal
normalizar_render_as <- function(x) {
  if (length(x) != 1L || is.na(x)) {
    stop("Render type must be a single non-missing value.", call. = FALSE)
  }

  valor <- trimws(tolower(as.character(x)))

  aliases <- c(
    "text" = "text",
    "texto" = "text",
    "qr" = "qr",
    "qr code" = "qr",
    "qrcode" = "qr",
    "image" = "image",
    "imagen" = "image"
  )

  if (!valor %in% names(aliases)) {
    stop(sprintf("Unsupported render type: %s", x), call. = FALSE)
  }

  unname(aliases[[valor]])
}

#' Choose the initial representation for detected content
#'
#' @param detected_content Detected source content.
#' @return Canonical render type: "text", "qr", or "image".
#' @keywords internal
render_as_inicial <- function(detected_content) {
  if (length(detected_content) != 1L || is.na(detected_content)) {
    return("text")
  }

  detected_content <- trimws(tolower(as.character(detected_content)))

  switch(
    detected_content,
    "text" = "text",
    "number" = "text",
    "date" = "text",
    "web_url" = "qr",
    "image_url" = "image",
    "embedded_image" = "image",
    "empty" = "text",
    "mixed" = "text",
    "text"
  )
}

#' Create a field mapping configuration
#'
#' @param field Template field name.
#' @param source Selected source column or source identifier.
#' @param detected_content Detected source content.
#' @param render_as Optional user-selected representation.
#' @param options Additional field-specific options.
#' @return A Chasqui field configuration.
#' @keywords internal
nuevo_mapeo_campo <- function(
    field,
    source = NULL,
    detected_content = "text",
    render_as = NULL,
    options = list()
) {
  if (length(field) != 1L || is.na(field) || !nzchar(trimws(field))) {
    stop("Field name cannot be empty.", call. = FALSE)
  }

  if (is.null(render_as)) {
    render_as <- render_as_inicial(detected_content)
  } else {
    render_as <- normalizar_render_as(render_as)
  }

  estructura <- list(
    field = as.character(field),
    source = source,
    detected_content = as.character(detected_content),
    render_as = render_as,
    options = options
  )

  class(estructura) <- c("chasqui_field_mapping", "list")
  estructura
}

#' Check whether an object is a Chasqui field mapping
#'
#' @param x Object to test.
#' @return Logical scalar.
#' @keywords internal
es_mapeo_campo <- function(x) {
  inherits(x, "chasqui_field_mapping")
}

# Inspect a bounded sample. This classifies the source content, not the name
# of a column or the final appearance of a Word placeholder.
.detectar_contenido_columna <- function(x, max_muestra = 50L) {
  if (!length(x)) return("empty")
  if (inherits(x, "Date") || inherits(x, "POSIXt")) return("date")
  if (is.numeric(x)) return("number")
  if (!is.atomic(x) || is.list(x)) return("mixed")
  max_muestra <- as.integer(max_muestra)
  if (length(max_muestra) != 1L || is.na(max_muestra) || max_muestra < 1L)
    stop("Sample size must be a positive integer.", call. = FALSE)
  # Inspect a bounded number of widely distributed cells; avoid converting
  # the full column to character solely to classify it.
  n_candidatos <- min(length(x), 3L * max_muestra)
  pos <- unique(as.integer(round(seq(1, length(x), length.out = n_candidatos))))
  candidatos <- x[pos]
  valores <- trimws(as.character(candidatos))
  validos <- which(!is.na(candidatos) & nzchar(valores))
  if (!length(validos)) return("empty")
  if (length(validos) > max_muestra) {
    pos_muestra <- unique(as.integer(round(seq(1, length(validos),
                                                 length.out = max_muestra))))
    validos <- validos[pos_muestra]
  }
  muestra <- valores[validos]
  clases <- vapply(muestra, .tipo_url_imagen, character(1), USE.NAMES = FALSE)
  if (length(unique(clases)) == 1L) clases[[1L]] else "mixed"
}

# Only placeholders explicitly configured for Word are overridden. Remaining
# names retain the legacy qr_* convention for direct R callers.
.tipos_render_campos <- function(campos, render_as = NULL) {
  campos <- normalizar_nombre(campos)
  tipos <- stats::setNames(ifelse(es_campo_qr(campos), "qr", "text"), campos)
  if (is.null(render_as) || !length(render_as)) return(tipos)
  if (is.null(names(render_as)) || anyNA(names(render_as)) ||
      any(!nzchar(names(render_as)))) {
    stop("Render types must be named by template field.", call. = FALSE)
  }
  claves <- normalizar_nombre(names(render_as))
  if (anyDuplicated(claves))
    stop("Render types must have unique field names.", call. = FALSE)
  for (i in seq_along(claves)) {
    if (claves[[i]] %in% campos)
      tipos[[claves[[i]]]] <- normalizar_render_as(render_as[[i]])
  }
  tipos
}
