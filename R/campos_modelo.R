
# Normalización de tipos de contenido

# Normaliza el tipo de representación de un campo.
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

# Determina la representación inicial según el contenido detectado.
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


# Configuración de campos

# Crea una configuración de asignación para un campo.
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

# Comprueba si un objeto es una configuración de campo.
es_mapeo_campo <- function(x) {
  inherits(x, "chasqui_field_mapping")
}


# Detección del contenido de datos

# Clasifica el contenido de una columna utilizando una muestra limitada.
.detectar_contenido_columna <- function(x, max_muestra = 50L) {
  if (!length(x)) return("empty")
  if (inherits(x, "Date") || inherits(x, "POSIXt")) return("date")
  if (is.numeric(x)) return("number")
  if (!is.atomic(x) || is.list(x)) return("mixed")
  
  max_muestra <- as.integer(max_muestra)
  
  if (length(max_muestra) != 1L || is.na(max_muestra) || max_muestra < 1L)
    stop("Sample size must be a positive integer.", call. = FALSE)
  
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


# Asignación de tipos de representación

# Determina los tipos de renderizado y aplica las configuraciones explícitas.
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
