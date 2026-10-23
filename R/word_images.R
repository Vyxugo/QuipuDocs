# Phase 6: optional Word images, independent of the legacy QR renderer.
# Image resources are retrieved on demand and kept out of user-visible HTML.

.marca_imagen <- "@@CHIM([0-9]+)@@"

.validar_dim_word <- function(x, campo) {
  if (!is.numeric(x) || length(x) != 1L || is.na(x) ||
      !is.finite(x) || x < 0.2 || x > 100)
    stop(sprintf("'%s' must be between 0.2 and 100 cm.", campo), call. = FALSE)
  as.numeric(x)
}

.opciones_imagen_word <- function(image_options, campo, default = "fit") {
  modo <- default
  if (!is.null(image_options) && !is.null(image_options[[campo]])) {
    op <- image_options[[campo]]
    modo <- if (is.list(op)) op$fit %||% default else op
  }
  if (!is.character(modo) || length(modo) != 1L || is.na(modo) ||
      !modo %in% c("fit", "fill"))
    stop(paste0("Invalid image fitting for {{", campo, "}} (use fit or fill)."), call. = FALSE)
  modo
}

# A border option belongs to the IMAGE marker, not to a shared source column.
# Never mutate decorative shapes or fixed pictures.
.preservar_borde_imagen_word <- function(estado, indice) {
  campo <- names(estado$imagenes)[[indice]]
  op <- if (is.list(estado$options)) estado$options[[campo]] else NULL
  valor <- if (is.list(op)) op$preserve_shape_border else NULL
  if (is.null(valor)) return(FALSE)
  if (!is.logical(valor) || length(valor) != 1L || is.na(valor))
    stop(paste0("Invalid Preserve shape border option for {{", campo, "}}."),
         call. = FALSE)
  isTRUE(valor)
}

# Word stores some drawing text twice inside mc:AlternateContent: once in the
# modern Choice representation and once in the legacy Fallback. Select a single
# visible branch for inspection only; never edit the original template parts.
.seleccionar_ramas_word <- function(xml) {
  alternativos <- xml2::xml_find_all(xml, "//*[local-name()='AlternateContent']")
  for (alternativo in rev(as.list(alternativos))) {
    ramas <- xml2::xml_children(alternativo)
    if (length(ramas) < 2L) next
    nombres <- vapply(ramas, xml2::xml_name, character(1))
    tiene_texto <- vapply(ramas, function(rama)
      length(xml2::xml_find_all(rama, ".//w:t", .ns_qr)) > 0L,
      logical(1))
    choice <- which(grepl("(^|:)Choice$", nombres))
    fallback <- which(grepl("(^|:)Fallback$", nombres))
    preferidas <- choice[tiene_texto[choice]]
    if (length(preferidas)) {
      elegido <- preferidas[[1L]]
    } else if (length(fallback) && any(tiene_texto[fallback])) {
      elegido <- fallback[which(tiene_texto[fallback])[[1L]]]
    } else if (length(choice)) {
      elegido <- choice[[1L]]
    } else if (length(fallback)) {
      elegido <- fallback[[1L]]
    } else {
      next
    }
    xml2::xml_remove(ramas[-elegido])
  }
  xml
}

# Detect whether fields occur inside modern Word shapes, outside shapes, or both.
# Inspect paragraph text rather than assuming a field name encodes placement.
.ubicaciones_campos_word <- function(plantilla) {
  carpeta <- tempfile("chasqui_field_context_")
  dir.create(carpeta)
  on.exit(unlink(carpeta, recursive = TRUE), add = TRUE)
  zip::unzip(plantilla, exdir = carpeta)
  resultado <- list()
  for (parte in .partes_texto(carpeta)) {
    xml <- .seleccionar_ramas_word(xml2::read_xml(parte))
    for (parrafo in xml2::xml_find_all(xml, "//w:p", .ns_qr)) {
      # Both DrawingML and VML textboxes contain w:txbxContent. A paragraph
      # that ANCHORS a shape is not itself an inline image field.
      dentro <- !inherits(xml2::xml_find_first(
        parrafo, "ancestor::w:txbxContent | ancestor::wps:wsp | ancestor::v:textbox",
        .ns_qr), "xml_missing")
      ruta_texto <- if (dentro) ".//w:t" else
        ".//w:t[not(ancestor::w:txbxContent) and not(ancestor::v:textbox)]"
      txt <- paste(xml2::xml_text(xml2::xml_find_all(parrafo, ruta_texto, .ns_qr)), collapse = "")
      m <- regmatches(txt, gregexpr("\\{\\{[^{}]+\\}\\}", txt, perl = TRUE))[[1L]]
      if (!length(m)) next
      para <- if (dentro) "shape" else "inline"
      for (valor in m) {
        campo <- normalizar_nombre(substr(valor, 3L, nchar(valor) - 2L))
        if (nzchar(campo)) resultado[[campo]] <- unique(c(resultado[[campo]], para))
      }
    }
  }
  resultado
}

# Page and margin sizes are in twentieths of a point (twips). The smallest
# section is conservative for templates containing multiple Word sections.
.limites_pagina_word <- function(dir) {
  ruta <- file.path(dir, "word", "document.xml")
  xml <- xml2::read_xml(ruta)
  secciones <- xml2::xml_find_all(xml, "//w:sectPr", .ns_qr)
  if (!length(secciones)) return(list(width = 16, height = 24.7))
  tamanos <- lapply(secciones, function(sec) {
    sz <- xml2::xml_find_first(sec, "w:pgSz", .ns_qr)
    mar <- xml2::xml_find_first(sec, "w:pgMar", .ns_qr)
    numero <- function(nodo, nombre, fallback) {
      v <- suppressWarnings(as.numeric(xml2::xml_attr(nodo, nombre, ns = .ns_qr)))
      if (length(v) != 1L || !is.finite(v) || v < 0) fallback else v
    }
    # A4 in twips, 1 inch on each side when the template omits the values.
    w <- numero(sz, "w", 11906)
    h <- numero(sz, "h", 16838)
    left <- numero(mar, "left", 1440)
    right <- numero(mar, "right", 1440)
    top <- numero(mar, "top", 1440)
    bottom <- numero(mar, "bottom", 1440)
    c(width = (w - left - right) / 567,
      height = (h - top - bottom) / 567)
  })
  ancho <- min(vapply(tamanos, `[[`, numeric(1), "width"))
  alto <- min(vapply(tamanos, `[[`, numeric(1), "height"))
  if (!is.finite(ancho) || !is.finite(alto) || ancho <= 0 || alto <= 0)
    stop("Invalid Word section dimensions or margins.", call. = FALSE)
  list(width = min(ancho, 35), height = min(alto, 35))
}

# A table cell may be smaller than the page's writable width. Use its declared
# fixed width as an additional upper bound, without rewriting table geometry.
.limite_celda_word <- function(nodo, ancho_pagina) {
  celda <- xml2::xml_find_first(nodo, "ancestor::w:tc[1]", .ns_qr)
  if (inherits(celda, "xml_missing")) return(ancho_pagina)
  t <- xml2::xml_find_first(celda, "w:tcPr/w:tcW", .ns_qr)
  tipo <- xml2::xml_attr(t, "type", ns = .ns_qr)
  valor <- suppressWarnings(as.numeric(xml2::xml_attr(t, "w", ns = .ns_qr)))
  if (length(valor) != 1L || !is.finite(valor) || valor <= 0 ||
      !identical(tipo, "dxa")) return(ancho_pagina)
  min(ancho_pagina, max(0.2, valor / 567 - 0.3))
}

# Inline images have one field-specific width; height follows source aspect
# ratio. The page/paragraph container can only reduce these dimensions.
.dimensiones_imagen_inline <- function(estado, indice, nodo) {
  campo <- names(estado$imagenes)[[indice]]
  config <- if (is.list(estado$options)) estado$options[[campo]] else NULL
  if (!is.list(config)) config <- list()  # Old 'fit' strings apply to shapes only.
  solicitado <- .validar_dim_word(config$width_cm %||% estado$width_cm,
                                   paste0("image width for {{", campo, "}}"))
  alto_usuario <- config$max_height_cm %||% estado$max_height_cm
  if (!is.null(alto_usuario)) alto_usuario <- .validar_dim_word(alto_usuario,
                                           paste0("maximum height for {{", campo, "}}"))
  dims <- estado$dimensions[[campo]]
  proporcion <- as.numeric(dims[["height"]]) / as.numeric(dims[["width"]])
  ancho_max <- .limite_celda_word(nodo, estado$page$width)
  alto_max <- min(estado$page$height, alto_usuario %||% Inf)
  ancho <- min(solicitado, ancho_max, alto_max / proporcion, 35, 35 / proporcion)
  if (!is.finite(ancho) || ancho < 0.2 || ancho * proporcion < 0.2)
    stop(paste0("Insufficient Word space for image {{", campo, "}}."), call. = FALSE)
  c(width = round(ancho * 360000), height = round(ancho * proporcion * 360000))
}

# A mapped embedded image is represented by an explicit source reference, not
# by the Excel cell's cached #VALUE! or by an ordered media filename guess.
.ruta_imagen_word <- function(valor, referencia, cache_dir, allow_local_images = TRUE) {
  if (!is.null(referencia)) {
    archivo <- referencia$xlsx_file
    media <- referencia$media_part
    if (!is.character(archivo) || length(archivo) != 1L ||
        !file.exists(archivo) || !is.character(media) || length(media) != 1L)
      stop("The Excel image source is no longer available.", call. = FALSE)
    partes <- .xlsx_partes(archivo)
    if (!media %in% names(partes) || !startsWith(media, "xl/media/"))
      stop("The Excel image relationship is invalid.", call. = FALSE)
    r <- .xlsx_extraer_media(archivo, partes, media, cache_dir,
                            max_bytes = 50 * 1024^2)
    return(r$local_path)
  }
  if (is.list(valor) && is.character(valor$local_path) &&
      identical(valor$status, "ok")) valor <- valor$local_path
  if (!is.character(valor) || length(valor) != 1L || is.na(valor) ||
      !nzchar(trimws(valor))) stop("The image field is empty.", call. = FALSE)
  valor <- trimws(valor)
  if (grepl("^https?://", valor, ignore.case = TRUE)) {
    r <- resolver_imagen_url(valor, cache_dir = cache_dir,
                             max_bytes = 50 * 1024^2)
    if (!identical(r$status, "ok"))
      stop(paste0("Could not retrieve the image: ", r$error), call. = FALSE)
    return(r$local_path)
  }
  if (!isTRUE(allow_local_images))
    stop("Only HTTPS image URLs or indexed Excel cell images are accepted in the web app.",
         call. = FALSE)
  if (!file.exists(valor) || dir.exists(valor))
    stop("The image file does not exist or is not an accessible HTTPS image URL.",
         call. = FALSE)
  valor
}

.validar_imagen_word <- function(ruta) {
  if (!file.exists(ruta) || is.na(file.info(ruta)$size) ||
      file.info(ruta)$size < 1 || file.info(ruta)$size > 50 * 1024^2)
    stop("The image is empty or exceeds 50 MiB.", call. = FALSE)
  tipo <- .tipo_imagen_firma(ruta)
  if (is.na(tipo)) stop("Unsupported image bytes (PNG, JPEG, WebP only).", call. = FALSE)
  .dimensionar_imagen(ruta, tipo)
  invisible(ruta)
}

.preparar_imagenes_word <- function(valores, campos, cache_dir, allow_local_images = TRUE) {
  referencias <- attr(valores, "chasqui_image_refs")
  imagenes <- list()
  for (campo in campos) {
    referencia <- if (is.list(referencias)) referencias[[campo]] else NULL
    ruta <- tryCatch(.ruta_imagen_word(valores[[campo]], referencia, cache_dir, allow_local_images),
      error = function(e) stop(paste0("Image {{", campo, "}}: ", conditionMessage(e)), call. = FALSE))
    .validar_imagen_word(ruta)
    imagenes[[campo]] <- ruta
  }
  imagenes
}

# Encode the desired physical box at a bounded screen resolution. Fit preserves
# the whole image (letterboxing); Fill crops the centre. Never stretch content.
.generar_png_word <- function(ruta, destino, ancho_emu, alto_emu, modo) {
  if (!is.finite(ancho_emu) || !is.finite(alto_emu) ||
      ancho_emu < 72000 || alto_emu < 72000 ||
      ancho_emu > 12600000 || alto_emu > 12600000)
    stop("The Word image box has invalid dimensions.", call. = FALSE)
  ancho <- as.integer(max(16, min(2400, round(ancho_emu / 360000 * 120))))
  alto <- as.integer(max(16, min(2400, round(alto_emu / 360000 * 120))))
  original <- magick::image_read(ruta)
  if (length(original) > 1L) original <- original[1L]
  geometria <- sprintf("%dx%d%s", ancho, alto,
                       if (identical(modo, "fill")) "^" else "")
  reducido <- magick::image_resize(original, geometria)
  encuadrado <- magick::image_extent(reducido, sprintf("%dx%d", ancho, alto),
                                     gravity = "center", color = "white")
  magick::image_write(encuadrado, path = destino, format = "png")
  invisible(destino)
}

# The relationship is added to the CURRENT part (document, header or footer).
.nueva_relacion_imagen_word <- function(dir, parte, archivo, contador) {
  relf <- .archivo_rels(dir, parte)
  dir.create(dirname(relf), recursive = TRUE, showWarnings = FALSE)
  if (file.exists(relf)) {
    xml <- xml2::read_xml(relf)
  } else {
    xml <- xml2::read_xml('<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"/>')
  }
  anteriores <- xml2::xml_attr(xml2::xml_find_all(xml,
    "//*[local-name()='Relationship']"), "Id")
  id <- paste0("rIdChIM", contador)
  j <- 1L
  while (id %in% anteriores) {
    id <- paste0("rIdChIM", contador, "_", j)
    j <- j + 1L
  }
  xml2::xml_add_child(xml, xml2::read_xml(sprintf(paste0(
    '<Relationship xmlns="http://schemas.openxmlformats.org/package/2006/relationships" ',
    'Id="%s" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" ',
    'Target="media/%s"/>'), id, archivo)))
  xml2::write_xml(xml, relf)
  id
}

.nuevo_recurso_imagen_word <- function(estado, parte, indice, ancho, alto) {
  if (is.na(indice) || indice < 1L || indice > length(estado$imagenes))
    stop("Word image marker index is invalid.", call. = FALSE)
  campo <- names(estado$imagenes)[[indice]]
  modo <- if (is.null(estado$inline_mode))
    .opciones_imagen_word(estado$options, campo, estado$fit) else estado$inline_mode
  estado$numero <- estado$numero + 1L
  archivo <- sprintf("chasqui_img_%04d.png", estado$numero)
  usados <- tolower(list.files(file.path(estado$dir, "word", "media")))
  while (tolower(archivo) %in% usados) {
    estado$numero <- estado$numero + 1L
    archivo <- sprintf("chasqui_img_%04d.png", estado$numero)
  }
  destino <- file.path(estado$dir, "word", "media", archivo)
  dir.create(dirname(destino), recursive = TRUE, showWarnings = FALSE)
  .generar_png_word(estado$imagenes[[indice]], destino, ancho, alto, modo)
  .nueva_relacion_imagen_word(estado$dir, parte, archivo, estado$numero)
}

.xml_picture_image <- function(relacion, id, ancho, alto) {
  sprintf(paste0(
    '<pic:pic %s><pic:nvPicPr>',
    '<pic:cNvPr id="%d" name="Chasqui image"/><pic:cNvPicPr/>',
    '</pic:nvPicPr><pic:blipFill><a:blip r:embed="%s"/>',
    '<a:stretch><a:fillRect/></a:stretch></pic:blipFill>',
    '<pic:spPr><a:xfrm><a:off x="0" y="0"/>',
    '<a:ext cx="%d" cy="%d"/></a:xfrm>',
    '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>',
    '</pic:spPr></pic:pic>'),
    .ns_qr_xml, id, relacion, round(ancho), round(alto))
}

.xml_run_image <- function(relacion, ancho, alto, id) {
  sprintf(paste0(
    '<w:r %s><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0">',
    '<wp:extent cx="%d" cy="%d"/>',
    '<wp:docPr id="%d" name="Chasqui image"/>',
    '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">',
    '%s</a:graphicData></a:graphic>',
    '</wp:inline></w:drawing></w:r>'),
    .ns_qr_xml, round(ancho), round(alto), id,
    .xml_picture_image(relacion, id, ancho, alto))
}

.indice_imagen_forma <- function(texto) {
  m <- regexec(paste0("^\\s*", .marca_imagen, "\\s*$"), texto, perl = TRUE)
  hallazgo <- regmatches(texto, m)[[1L]]
  if (length(hallazgo) == 2L) return(as.integer(hallazgo[[2L]]))
  if (grepl("@@CHIM", texto, fixed = TRUE))
    stop("A Word shape containing an image must contain only one image field.",
         call. = FALSE)
  NA_integer_
}

.insertar_imagenes_formas <- function(xml, estado, parte) {
  usados <- integer()
  formas <- xml2::xml_find_all(xml, "//wps:wsp[.//w:t]", .ns_qr)
  for (forma in formas) {
    txt <- paste(xml2::xml_text(xml2::xml_find_all(forma, ".//w:t", .ns_qr)), collapse = "")
    if (!grepl("@@CHIM", txt, fixed = TRUE)) next
    idx <- .indice_imagen_forma(txt)
    posicion <- xml2::xml_find_first(forma,
      "ancestor::wp:anchor[1] | ancestor::wp:inline[1]", .ns_qr)
    ext <- xml2::xml_find_first(posicion, "wp:extent", .ns_qr)
    ancho <- suppressWarnings(as.numeric(xml2::xml_attr(ext, "cx")))
    alto <- suppressWarnings(as.numeric(xml2::xml_attr(ext, "cy")))
    sp <- xml2::xml_find_first(forma, "wps:spPr", .ns_qr)
    geom <- xml2::xml_find_first(sp, "a:prstGeom", .ns_qr)
    if (inherits(sp, "xml_missing") || inherits(geom, "xml_missing") ||
        is.na(ancho) || is.na(alto) ||
        !xml2::xml_attr(geom, "prst") %in% c("rect", "roundRect", "ellipse"))
      stop("Image shapes require a modern rectangle, rounded rectangle or ellipse with valid dimensions.",
           call. = FALSE)
    relacion <- .nuevo_recurso_imagen_word(estado, parte, idx, ancho, alto)
    rellenos <- xml2::xml_find_all(sp,
      "a:solidFill | a:noFill | a:gradFill | a:blipFill | a:pattFill | a:grpFill",
      .ns_qr)
    if (length(rellenos)) xml2::xml_remove(rellenos)
    xml2::xml_add_sibling(geom, xml2::read_xml(sprintf(
      '<a:blipFill %s><a:blip r:embed="%s"/><a:stretch><a:fillRect/></a:stretch></a:blipFill>',
      .ns_qr_xml, relacion)), .where = "after")
    if (!.preservar_borde_imagen_word(estado, idx)) {
      # Explicit a:noFill overrides a visible or inherited DrawingML outline.
      lineas <- xml2::xml_find_all(sp, "a:ln", .ns_qr)
      if (length(lineas)) xml2::xml_remove(lineas)
      xml2::xml_add_child(sp, xml2::read_xml(sprintf(
        '<a:ln %s><a:noFill/></a:ln>', .ns_qr_xml)))
    }
    xml2::xml_remove(xml2::xml_find_all(forma, "wps:txbx", .ns_qr))
    usados <- c(usados, idx)
  }
  # Match legacy VML shape variants, including mc:Fallback for modern shapes.
  vml <- xml2::xml_find_all(xml,
    "//v:shape[.//w:t] | //v:rect[.//w:t] | //v:roundrect[.//w:t] | //v:oval[.//w:t]", .ns_qr)
  for (forma in vml) {
    txt <- paste(xml2::xml_text(xml2::xml_find_all(forma, ".//w:t", .ns_qr)), collapse = "")
    if (!grepl("@@CHIM", txt, fixed = TRUE)) next
    idx <- .indice_imagen_forma(txt)
    estilo <- xml2::xml_attr(forma, "style")
    if (is.na(estilo)) estilo <- ""
    ancho <- .vml_lado_emu(estilo, "width")
    alto <- .vml_lado_emu(estilo, "height")
    relacion <- .nuevo_recurso_imagen_word(estado, parte, idx, ancho, alto)
    xml2::xml_remove(xml2::xml_find_all(forma, "./v:textbox | ./v:imagedata | ./v:fill", .ns_qr))
    xml2::xml_add_child(forma, xml2::read_xml(sprintf(
      '<v:imagedata %s r:id="%s" title="Chasqui image"/>',
      .ns_qr_xml, relacion)))
    if (!.preservar_borde_imagen_word(estado, idx)) {
      # VML stroked=f disables the original stroke without touching geometry.
      xml2::xml_set_attr(forma, "stroked", "f")
    }
    usados <- c(usados, idx)
  }
  unique(usados)
}

.insertar_imagenes_inline <- function(xml, estado, parte,
                                      contador = .contador_dibujos(xml)) {
  usados <- integer()
  nodos <- xml2::xml_find_all(xml, ".//w:t", .ns_qr)
  for (nodo in nodos) {
    t <- nodo
    repeat {
      texto <- xml2::xml_text(t)
      m <- regexec(.marca_imagen, texto, perl = TRUE)[[1L]]
      if (m[[1L]] == -1L) break
      tam <- attr(m, "match.length")
      idx <- as.integer(substr(texto, m[[2L]], m[[2L]] + tam[[2L]] - 1L))
      medidas <- .dimensiones_imagen_inline(estado, idx, t)
      ancho <- medidas[["width"]]
      alto <- medidas[["height"]]
      estado$inline_mode <- "fit"   # The canvas matches the original aspect ratio.
      relacion <- .nuevo_recurso_imagen_word(estado, parte, idx, ancho, alto)
      estado$inline_mode <- NULL
      antes <- substr(texto, 1L, m[[1L]] - 1L)
      despues <- substr(texto, m[[1L]] + tam[[1L]], nchar(texto))
      original <- xml2::xml_parent(t)
      xml2::xml_set_text(t, antes)
      xml2::xml_set_attr(t, "xml:space", "preserve")
      dibujo <- xml2::xml_add_sibling(original,
        xml2::read_xml(.xml_run_image(relacion, ancho, alto,
                                      .nuevo_id_dibujo(contador))), .where = "after")
      usados <- c(usados, idx)
      if (!nzchar(despues)) break
      nuevo <- xml2::read_xml(sprintf(
        '<w:r %s><w:t xml:space="preserve"/></w:r>', .ns_qr_xml))
      rpr <- xml2::xml_find_first(original, "w:rPr", .ns_qr)
      if (!inherits(rpr, "xml_missing")) xml2::xml_add_child(nuevo, rpr, .where = 0)
      nuevo_t <- xml2::xml_find_first(nuevo, "w:t", .ns_qr)
      xml2::xml_set_text(nuevo_t, despues)
      r <- xml2::xml_add_sibling(dibujo, nuevo, .where = "after")
      t <- xml2::xml_find_first(r, "w:t", .ns_qr)
    }
  }
  unique(usados)
}

.nuevos_marcadores_imagen <- function(imagenes) {
  stats::setNames(as.list(seq_along(imagenes)), names(imagenes))
}
