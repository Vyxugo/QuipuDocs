.ns_w <- c(w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main")

.partes_texto <- function(dir) {
  p <- c(file.path(dir, "word", "document.xml"),
         list.files(file.path(dir, "word"), pattern = "^(header|footer|footnotes|endnotes)[0-9]*\\.xml$",
                    full.names = TRUE))
  p[file.exists(p)]
}

.texto_parrafos <- function(xml) {
  ps <- xml2::xml_find_all(xml, "//w:p", .ns_w)
  vapply(ps, function(p) paste(xml2::xml_text(xml2::xml_find_all(p, ".//w:t", .ns_w)), collapse = ""), character(1))
}

campos_plantilla <- function(plantilla) {
  if (!file.exists(plantilla)) stop("Template not found: ", plantilla, call. = FALSE)
  tmp <- tempfile("chasqui_"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE))
  zip::unzip(plantilla, exdir = tmp)
  txt <- unlist(lapply(.partes_texto(tmp), function(f) .texto_parrafos(xml2::read_xml(f))))
  campos_en_texto(txt)
}

.reemplazar_en_parrafo <- function(p, localizar, valor_de) {
  tn <- xml2::xml_find_all(p, ".//w:t", .ns_w)
  if (!length(tn)) return(invisible(0L))
  textos <- xml2::xml_text(tn)
  completo <- paste(textos, collapse = "")
  loc <- localizar(completo)
  if (!length(loc$ini)) return(invisible(0L))
  chars <- strsplit(completo, "")[[1]]
  nodo_de <- rep(seq_along(textos), nchar(textos))
  salida <- as.list(chars)
  for (k in seq_along(loc$ini)) {
    s <- loc$ini[k]; e <- s + loc$largo[k] - 1
    val <- valor_de(substr(completo, s, e))
    for (q in s:e) salida[[q]] <- ""
    salida[[s]] <- val
  }
  nuevos <- vapply(seq_along(textos), function(i) paste(unlist(salida[nodo_de == i]), collapse = ""), character(1))
  for (i in seq_along(tn)) {
    if (identical(nuevos[i], textos[i])) next
    partes <- strsplit(nuevos[i], "\r?\n")[[1]]
    if (!length(partes)) partes <- ""
    if (grepl("\n$", nuevos[i])) partes <- c(partes, "")
    xml2::xml_set_text(tn[[i]], partes[1])
    xml2::xml_set_attr(tn[[i]], "xml:space", "preserve")
    if (length(partes) > 1) {
      ancla <- tn[[i]]
      for (parte in partes[-1]) {
        br <- xml2::xml_add_sibling(ancla, "w:br", .where = "after")
        ancla <- xml2::xml_add_sibling(br, "w:t", parte, .where = "after")
        xml2::xml_set_attr(ancla, "xml:space", "preserve")
      }
    }
  }
  invisible(length(loc$ini))
}

.sin_loc <- function() list(ini = integer(), largo = integer())

.reemplazar_parrafo <- function(p, valores, qr = list(), image = list(),
                                 preserve_unassigned = character()) {
  .reemplazar_en_parrafo(p,
                         localizar = function(txt) {
                           if (!grepl("{{", txt, fixed = TRUE)) return(.sin_loc())
                           m <- gregexpr(.patron_campo, txt, perl = TRUE)[[1]]
                           if (m[1] == -1) return(.sin_loc())
                           list(ini = as.integer(m), largo = attr(m, "match.length"))
                         },
                         valor_de = function(campo) {
                           clave <- normalizar_nombre(sub(.patron_campo, "\\1", campo, perl = TRUE))
                           if (clave %in% preserve_unassigned) return(campo)
                           if (!is.null(qr[[clave]])) return(paste0("@@CHQR", qr[[clave]], "@@"))
                           if (!is.null(image[[clave]])) return(paste0("@@CHIM", image[[clave]], "@@"))
                           val <- valores[[clave]]
                           if (is.null(val) || is.na(val)) "" else as.character(val)
                         })
}

editar_campos_docx <- function(plantilla, salida, renombrar = NULL, quitar = NULL, agregar = NULL) {
  ren <- if (length(renombrar)) stats::setNames(normalizar_nombre(renombrar), normalizar_nombre(names(renombrar))) else character()
  qui <- normalizar_nombre(quitar %||% character())
  if (!is.null(agregar)) {
    if (!nzchar(agregar$buscar %||% "") || !nzchar(normalizar_nombre(agregar$campo %||% "")))
      stop("To add a field give the Word text and the field name.", call. = FALSE)
    nuevo_campo <- paste0("{{", normalizar_nombre(agregar$campo), "}}")
  }
  tmp <- tempfile("chasqui_"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE))
  zip::unzip(plantilla, exdir = tmp)
  cambios <- 0L
  clave_de <- function(campo) normalizar_nombre(sub(.patron_campo, "\\1", campo, perl = TRUE))
  loc_campos <- function(txt, claves) {
    if (!grepl("{{", txt, fixed = TRUE)) return(.sin_loc())
    m <- gregexpr(.patron_campo, txt, perl = TRUE)[[1]]
    if (m[1] == -1) return(.sin_loc())
    ini <- as.integer(m); largo <- attr(m, "match.length")
    ok <- vapply(seq_along(ini), function(k) clave_de(substr(txt, ini[k], ini[k] + largo[k] - 1)) %in% claves, logical(1))
    list(ini = ini[ok], largo = largo[ok])
  }
  for (f in .partes_texto(tmp)) {
    xml <- xml2::read_xml(f)
    for (p in xml2::xml_find_all(xml, "//w:p", .ns_w)) {
      if (length(ren)) cambios <- cambios + .reemplazar_en_parrafo(p, function(t) loc_campos(t, names(ren)),
                                                                   function(campo) paste0("{{", ren[[clave_de(campo)]], "}}"))
      if (length(qui)) cambios <- cambios + .reemplazar_en_parrafo(p, function(t) loc_campos(t, qui), function(campo) "")
      if (!is.null(agregar)) cambios <- cambios + .reemplazar_en_parrafo(p,
                                                                         function(t) { m <- gregexpr(agregar$buscar, t, fixed = TRUE)[[1]]
                                                                         if (m[1] == -1) .sin_loc() else list(ini = as.integer(m), largo = attr(m, "match.length")) },
                                                                         function(campo) nuevo_campo)
    }
    xml2::write_xml(xml, f)
  }
  dir.create(dirname(salida), showWarnings = FALSE, recursive = TRUE)
  salida <- file.path(normalizePath(dirname(salida), mustWork = TRUE), basename(salida))
  if (file.exists(salida)) file.remove(salida)
  archivos <- list.files(tmp, recursive = TRUE, all.files = TRUE, include.dirs = FALSE)
  archivos <- c("[Content_Types].xml", setdiff(archivos, "[Content_Types].xml"))
  zip::zip(salida, files = archivos, root = tmp, mode = "mirror")
  list(salida = salida, cambios = as.integer(cambios))
}

# QR drawing and relationship helpers live in R/word_qr.R.
# This keeps the Word text replacement independent of image placement.

rellenar_docx <- function(plantilla, valores, salida, qr_tam_cm = 3,
                          qr_fondo = "white", qr_color = "#000000",
                          qr_borde = "match", render_as = NULL,
                          image_fit = "fit", image_width_cm = 5,
                          image_height_cm = NULL, image_options = NULL,
                          image_cache_dir = NULL, allow_local_images = TRUE,
                          preserve_unassigned = character()) {
  preserve_unassigned <- normalizar_nombre(preserve_unassigned)
  image_fit <- match.arg(image_fit, c("fit", "fill"))
  image_width_cm <- .validar_dim_word(image_width_cm, "image_width_cm")
  if (!is.null(image_height_cm))
    image_height_cm <- .validar_dim_word(image_height_cm, "image_height_cm")
  qr_fondo <- match.arg(qr_fondo, c("white", "transparent"))
  qr_borde <- match.arg(qr_borde, c("match", "template", "none"))
  if (length(qr_color) != 1L || is.na(qr_color) ||
      !is.character(qr_color) || !grepl("^#[[:xdigit:]]{6}$", qr_color)) {
    stop("QR color must be a six-digit hex value such as #000000.", call. = FALSE)
  }
  # Protect scan contrast on the standard white QR background.
  canales <- as.numeric(grDevices::col2rgb(qr_color)[, 1L]) / 255
  lineales <- ifelse(canales <= 0.04045, canales / 12.92,
                     ((canales + 0.055) / 1.055)^2.4)
  luminancia <- sum(lineales * c(0.2126, 0.7152, 0.0722))
  if (identical(qr_fondo, "white") && 1.05 / (luminancia + 0.05) < 4.5) {
    stop("QR color has insufficient contrast against a white background.", call. = FALSE)
  }
  if (!is.numeric(qr_tam_cm) || length(qr_tam_cm) != 1L ||
      is.na(qr_tam_cm) || !is.finite(qr_tam_cm) || qr_tam_cm <= 0) {
    stop("'qr_tam_cm' must be a positive number.", call. = FALSE)
  }
  if (!file.exists(plantilla)) stop("Template not found: ", plantilla, call. = FALSE)
  imagen_refs <- attr(valores, "chasqui_image_refs")
  valores <- as.list(valores)
  names(valores) <- normalizar_nombre(names(valores))
  if (!is.null(imagen_refs)) attr(valores, "chasqui_image_refs") <- imagen_refs
  campos_docx <- campos_plantilla(plantilla)
  tipos <- .tipos_render_campos(unique(c(names(valores), campos_docx)), render_as)
  campos_imagen <- intersect(campos_docx, names(tipos)[tipos == "image"])
  campos_qr <- names(tipos)[tipos == "qr"]
  tmp <- tempfile("chasqui_")
  dir.create(tmp)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  zip::unzip(plantilla, exdir = tmp)

  # Generate each distinct QR field only once for this document.
  qr <- .preparar_imagenes_qr(tmp, valores, fondo = qr_fondo, color = qr_color,
                             campos_qr = campos_qr)
  if (length(campos_imagen)) {
    propia <- is.null(image_cache_dir)
    if (propia) {
      image_cache_dir <- crear_cache_imagenes()
      on.exit(limpiar_cache_imagenes(image_cache_dir), add = TRUE)
    } else .comprobar_cache_imagenes(image_cache_dir)
    imagenes <- .preparar_imagenes_word(valores, campos_imagen, image_cache_dir, allow_local_images)
    image_state <- new.env(parent = emptyenv())
    image_state$dir <- tmp
    image_state$imagenes <- imagenes
    image_state$options <- image_options
    image_state$fit <- image_fit
    image_state$width_cm <- image_width_cm
    image_state$max_height_cm <- image_height_cm
    image_state$page <- .limites_pagina_word(tmp)
    image_state$dimensions <- lapply(imagenes, function(ruta)
      .dimensionar_imagen(ruta, .tipo_imagen_firma(ruta)))
    image_state$numero <- 0L
    image_markers <- .nuevos_marcadores_imagen(imagenes)
  } else {
    image_state <- NULL
    image_markers <- list()
  }
  usados <- integer()
  valores_proceso <- valores
  valores_proceso[c(campos_qr, campos_imagen)] <- ""
  partes <- .partes_texto(tmp)

  for (f in partes) {
    xml <- xml2::read_xml(f)
    # A relationship Id belongs to a DOCX part, never to the whole ZIP.
    relaciones <- .ids_relaciones_qr(tmp, f, qr)
    for (p in xml2::xml_find_all(xml, "//w:p", .ns_w)) {
      .reemplazar_parrafo(p, valores_proceso, .qr_indices(qr), image_markers,
                           preserve_unassigned = preserve_unassigned)
    }

    # Drawn Word shapes use the shape dimensions. Other placeholders retain
    # the traditional inline insertion controlled by qr_tam_cm.
    contador <- .contador_dibujos(xml)
    dibujos <- .insertar_qr_formas(xml, relaciones, contador, fondo = qr_fondo,
                                   borde = qr_borde)
    inline <- .insertar_qr_inline(xml, relaciones,
                                 round(qr_tam_cm * 360000), contador)
    if (!is.null(image_state)) {
      .insertar_imagenes_formas(xml, image_state, f)
      .insertar_imagenes_inline(xml, image_state, f, contador = contador)
    }
    indices <- unique(c(dibujos, inline))
    if (length(indices)) {
      .registrar_qr_parte(tmp, f, qr, relaciones, indices)
      usados <- unique(c(usados, indices))
    }
    xml2::write_xml(xml, f)
  }

  # QR values without any placeholder do not become unused media files.
  todos <- seq_along(qr)
  for (i in setdiff(todos, usados)) {
    unlink(file.path(tmp, "word", "media", qr[[i]]$archivo))
  }
  if (length(usados) || (!is.null(image_state) && image_state$numero > 0L))
    .registrar_tipo_png(tmp)

  dir.create(dirname(salida), showWarnings = FALSE, recursive = TRUE)
  salida <- file.path(normalizePath(dirname(salida), mustWork = TRUE), basename(salida))
  if (file.exists(salida)) file.remove(salida)
  archivos <- list.files(tmp, recursive = TRUE, all.files = TRUE, include.dirs = FALSE)
  archivos <- c("[Content_Types].xml", setdiff(archivos, "[Content_Types].xml"))
  zip::zip(salida, files = archivos, root = tmp, mode = "mirror")
  invisible(salida)
}

