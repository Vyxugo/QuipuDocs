# QR placement in DOCX. Only this file manipulates DrawingML / VML images.
# All relationships are scoped to their XML part (document, header, footer).

.ns_qr <- c(
  w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main",
  wp = "http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing",
  a = "http://schemas.openxmlformats.org/drawingml/2006/main",
  pic = "http://schemas.openxmlformats.org/drawingml/2006/picture",
  wps = "http://schemas.microsoft.com/office/word/2010/wordprocessingShape",
  v = "urn:schemas-microsoft-com:vml",
  r = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
)

.ns_qr_xml <- paste(sprintf('xmlns:%s="%s"', names(.ns_qr), .ns_qr), collapse = " ")
.marca_qr <- "@@CHQR([0-9]+)@@"

# The media name must not overwrite an existing template image.
.preparar_imagenes_qr <- function(dir, valores, fondo = "white", color = "#000000",
                                  campos_qr = names(valores)[es_campo_qr(names(valores))]) {
  media <- file.path(dir, "word", "media")
  dir.create(media, showWarnings = FALSE, recursive = TRUE)
  usados <- tolower(list.files(media))
  qr <- list()
  for (campo in intersect(names(valores), campos_qr)) {
    v <- valores[[campo]]
    if (is.null(v) || length(v) != 1L || is.na(v) ||
        !nzchar(trimws(as.character(v)))) next
    idx <- length(qr) + 1L
    nombre <- sprintf("chasqui_qr%d.png", idx)
    n <- 1L
    while (tolower(nombre) %in% usados) {
      nombre <- sprintf("chasqui_qr%d_%d.png", idx, n)
      n <- n + 1L
    }
    ok <- tryCatch({
      generar_qr(as.character(v), file.path(media, nombre), tam = 400,
                 color = color, fondo = if (identical(fondo, "transparent")) "#FFFFFF00" else "#FFFFFF")
      TRUE
    }, error = function(e) {
      warning("QR field {{", campo, "}} left empty: ",
              conditionMessage(e), call. = FALSE)
      FALSE
    })
    if (ok) {
      usados <- c(usados, tolower(nombre))
      qr[[campo]] <- list(idx = idx, archivo = nombre)
    }
  }
  # Keep both field order and numeric index stable for legacy templates.
  for (i in seq_along(qr)) qr[[i]]$idx <- i
  qr
}

# Values fed to .reemplazar_parrafo() need a numeric marker index.
.qr_indices <- function(qr) {
  lapply(qr, function(x) x$idx)
}

.archivo_rels <- function(dir, parte) {
  file.path(dirname(parte), "_rels", paste0(basename(parte), ".rels"))
}

.ids_relaciones_qr <- function(dir, parte, qr) {
  relf <- .archivo_rels(dir, parte)
  existentes <- character()
  if (file.exists(relf)) {
    relxml <- xml2::read_xml(relf)
    nodos <- xml2::xml_find_all(relxml, "//*[local-name()='Relationship']")
    existentes <- xml2::xml_attr(nodos, "Id")
  }
  plan <- character(length(qr))
  for (i in seq_along(qr)) {
    base <- sprintf("rIdChQR%d", i)
    nuevo <- base
    sufijo <- 1L
    while (nuevo %in% c(existentes, plan)) {
      nuevo <- sprintf("%s_%d", base, sufijo)
      sufijo <- sufijo + 1L
    }
    plan[i] <- nuevo
  }
  plan
}

# IDs in wp:docPr must not collide with any ID already in this part.
.contador_dibujos <- function(xml) {
  nodos <- xml2::xml_find_all(xml, "//wp:docPr", .ns_qr)
  ids <- suppressWarnings(as.integer(xml2::xml_attr(nodos, "id")))
  id <- new.env(parent = emptyenv())
  id$siguiente <- max(c(9000L, ids[!is.na(ids)])) + 1L
  id
}

.nuevo_id_dibujo <- function(contador) {
  id <- contador$siguiente
  contador$siguiente <- id + 1L
  id
}

.xml_picture <- function(relacion, id, ancho, alto, offset_x = 0, offset_y = 0) {
  # Return one DrawingML picture; physical size is always square for QR.
  lado <- min(ancho, alto)
  sprintf(paste0(
    '<pic:pic %s><pic:nvPicPr>',
    '<pic:cNvPr id="%d" name="Chasqui QR"/><pic:cNvPicPr/>',
    '</pic:nvPicPr><pic:blipFill><a:blip r:embed="%s"/>',
    '<a:stretch><a:fillRect/></a:stretch></pic:blipFill>',
    '<pic:spPr><a:xfrm><a:off x="%d" y="%d"/>',
    '<a:ext cx="%d" cy="%d"/></a:xfrm>',
    '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>',
    '</pic:spPr></pic:pic>'),
    .ns_qr_xml, id, relacion, offset_x, offset_y, lado, lado)
}

.xml_run_qr <- function(relacion, lado_emu, id) {
  sprintf(paste0(
    '<w:r %s><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0">',
    '<wp:extent cx="%d" cy="%d"/>',
    '<wp:docPr id="%d" name="Chasqui QR"/>',
    '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">',
    '%s</a:graphicData></a:graphic>',
    '</wp:inline></w:drawing></w:r>'),
    .ns_qr_xml, lado_emu, lado_emu, id,
    .xml_picture(relacion, id, lado_emu, lado_emu))
}

.indice_qr_de_texto <- function(texto) {
  m <- regexec(paste0("^\\s*", .marca_qr, "\\s*$"), texto, perl = TRUE)
  matches <- regmatches(texto, m)[[1]]
  if (length(matches) == 2L) return(as.integer(matches[2]))
  if (grepl("@@CHQR", texto, fixed = TRUE)) {
    stop("A Word shape containing QR must contain only one QR field.", call. = FALSE)
  }
  NA_integer_
}

# Insert the picture INSIDE the existing text box rather than replacing
# a:graphicData. This keeps its fill, outline, anchoring and geometry intact.
# A QR in a rectangle or ellipse is centered in the safe interior.
.area_segura_qr <- function(ancho, alto, geometria = "rect") {
  if (!is.finite(ancho) || !is.finite(alto) || ancho <= 0 || alto <= 0) {
    stop("The Word QR shape has invalid dimensions.", call. = FALSE)
  }
  if (geometria %in% c("rect", "roundRect")) {
    # RoundRect corners are outside the 90% safe central square.
    factor <- if (identical(geometria, "roundRect")) 0.90 else 1
    return(round(min(ancho, alto) * factor))
  }
  if (identical(geometria, "ellipse")) {
    # Largest fully inscribed square in an ellipse, incl. its quiet zone.
    return(round(1 / sqrt(1 / ancho^2 + 1 / alto^2)))
  }
  stop(paste0("Unsupported Word QR shape geometry: ", geometria,
              ". Use a rectangle, rounded rectangle or ellipse."), call. = FALSE)
}

# Apply style only to a shape that actually holds a QR placeholder.
# "match" uses a white figure/outline for white QR, and no visible outline
# when the QR background is transparent. "template" leaves styling intact.
.formatear_forma_qr <- function(forma, fondo, borde) {
  if (identical(borde, "template")) return(invisible(NULL))
  sp <- xml2::xml_find_first(forma, "wps:spPr", .ns_qr)
  if (inherits(sp, "xml_missing")) {
    warning("Word QR shape styling cannot be changed; keeping its original appearance.",
            call. = FALSE)
    return(invisible(NULL))
  }
  solid <- function() xml2::read_xml(paste0(
    '<a:solidFill xmlns:a="', .ns_qr[["a"]], '"><a:srgbClr val="FFFFFF"/></a:solidFill>'))
  empty <- function() xml2::read_xml(paste0(
    '<a:noFill xmlns:a="', .ns_qr[["a"]], '"/>'))

  if (identical(fondo, "white")) {
    # Replace only the fill of the QR shape, not the page or other objects.
    fills <- xml2::xml_find_all(sp,
      "a:solidFill | a:noFill | a:gradFill | a:blipFill | a:pattFill | a:grpFill",
      .ns_qr)
    # Position the fill after geometry, per DrawingML shape property order.
    if (length(fills)) xml2::xml_remove(fills)
    geom <- xml2::xml_find_first(sp, "a:prstGeom | a:custGeom", .ns_qr)
    if (!inherits(geom, "xml_missing")) {
      xml2::xml_add_sibling(geom, solid(), .where = "after")
    } else {
      linea <- xml2::xml_find_first(sp, "a:ln", .ns_qr)
      if (!inherits(linea, "xml_missing")) {
        xml2::xml_add_sibling(linea, solid(), .where = "before")
      } else {
        xml2::xml_add_child(sp, solid())
      }
    }
  }

  linea <- xml2::xml_find_first(sp, "a:ln", .ns_qr)
  nuevo_relleno <- if (identical(borde, "none") ||
                      (identical(borde, "match") && identical(fondo, "transparent"))) {
    empty()
  } else solid()
  if (inherits(linea, "xml_missing")) {
    linea <- xml2::xml_add_child(sp, xml2::read_xml(paste0(
      '<a:ln xmlns:a="', .ns_qr[["a"]], '"/>')))
  }
  for (n in xml2::xml_find_all(linea,
    "a:solidFill | a:noFill | a:gradFill | a:blipFill | a:pattFill | a:grpFill",
    .ns_qr)) xml2::xml_remove(n)
  xml2::xml_add_child(linea, nuevo_relleno, .where = 0)
  invisible(NULL)
}

.formatear_vml_qr <- function(forma, fondo, borde) {
  if (identical(borde, "template")) return(invisible(NULL))
  if (identical(fondo, "white")) xml2::xml_set_attr(forma, "fillcolor", "#FFFFFF")
  if (identical(borde, "none") ||
      (identical(borde, "match") && identical(fondo, "transparent"))) {
    xml2::xml_set_attr(forma, "stroked", "f")
  } else {
    xml2::xml_set_attr(forma, "stroked", "t")
    xml2::xml_set_attr(forma, "strokecolor", "#FFFFFF")
  }
  invisible(NULL)
}

# For a square DrawingML shape, a QR image must fill the shape itself.
# A full-size wp:inline picture inside its text box can be scaled down by Word
# paragraph/text-box layout even when the declared EMU sizes match.
# The bitmap already contains the four-module quiet zone; no text inset is
# needed. Non-square and special shapes retain the existing safe inline path.
.rellenar_forma_cuadrada_qr <- function(forma, relacion) {
  sp <- xml2::xml_find_first(forma, "wps:spPr", .ns_qr)
  geom <- xml2::xml_find_first(sp, "a:prstGeom", .ns_qr)
  if (inherits(sp, "xml_missing") || inherits(geom, "xml_missing")) {
    stop("Cannot apply the QR image fill to this Word shape.", call. = FALSE)
  }
  # Shape properties may have a theme or an explicit solid/gradient fill.
  # The QR picture replaces ONLY that fill; its geometry, line, position and
  # other original properties remain in place.
  fills <- xml2::xml_find_all(sp,
    "a:solidFill | a:noFill | a:gradFill | a:blipFill | a:pattFill | a:grpFill",
    .ns_qr)
  if (length(fills)) xml2::xml_remove(fills)
  relleno <- xml2::read_xml(sprintf(paste0(
    '<a:blipFill %s><a:blip r:embed="%s"/>',
    '<a:stretch><a:fillRect/></a:stretch></a:blipFill>'),
    .ns_qr_xml, relacion))
  xml2::xml_add_sibling(geom, relleno, .where = "after")

  # A shape with the QR as its fill must not also display a text-box QR.
  # .indice_qr_de_texto() has already checked that the field is the only text.
  for (n in xml2::xml_find_all(forma,
    "wps:txbx/w:txbxContent//w:t", .ns_qr)) {
    xml2::xml_set_text(n, "")
  }
  invisible(NULL)
}

.centrar_parrafo_qr <- function(caja) {
  ps <- xml2::xml_find_all(caja, ".//w:p[.//w:t[contains(., '@@CHQR')]]", .ns_qr)
  for (p in ps) {
    pr <- xml2::xml_find_first(p, "w:pPr", .ns_qr)
    if (inherits(pr, "xml_missing")) {
      pr <- xml2::xml_add_child(p, xml2::read_xml(paste0(
        '<w:pPr xmlns:w="', .ns_qr[["w"]], '"/>')), .where = 0)
    }
    esp <- xml2::xml_find_first(pr, "w:spacing", .ns_qr)
    if (inherits(esp, "xml_missing")) esp <- xml2::xml_add_child(pr, "w:spacing")
    xml2::xml_set_attr(esp, "w:before", "0")
    xml2::xml_set_attr(esp, "w:after", "0")
    jc <- xml2::xml_find_first(pr, "w:jc", .ns_qr)
    if (inherits(jc, "xml_missing")) jc <- xml2::xml_add_child(pr, "w:jc")
    xml2::xml_set_attr(jc, "w:val", "center")
  }
}

.vml_lado_emu <- function(estilo, propiedad) {
  re <- paste0("(?:^|;)\\s*", propiedad,
               "\\s*:\\s*([0-9]+(?:\\.[0-9]+)?)\\s*(pt|cm|mm|in|px)(?:\\s*;|$)")
  hallazgo <- regmatches(estilo, regexec(re, estilo, perl = TRUE,
                                         ignore.case = TRUE))[[1]]
  if (length(hallazgo) != 3L) {
    stop("VML QR shape width and height must use pt, cm, mm, in or px.", call. = FALSE)
  }
  factores <- c(pt = 12700, cm = 360000, mm = 36000, `in` = 914400, px = 9525)
  as.numeric(hallazgo[2]) * factores[[tolower(hallazgo[3])]]
}

.insertar_qr_formas <- function(xml, relaciones, contador = .contador_dibujos(xml),
                              fondo = "white", borde = "match") {
  usados <- integer()
  formas <- xml2::xml_find_all(xml, "//wps:wsp[.//w:t]", .ns_qr)
  for (forma in formas) {
    texto <- paste(xml2::xml_text(xml2::xml_find_all(forma, ".//w:t", .ns_qr)), collapse = "")
    if (!grepl("@@CHQR", texto, fixed = TRUE)) next
    idx <- .indice_qr_de_texto(texto)
    if (is.na(idx) || idx > length(relaciones)) {
      stop("QR marker index is invalid.", call. = FALSE)
    }
    posicion <- xml2::xml_find_first(forma,
      "ancestor::wp:anchor[1] | ancestor::wp:inline[1]", .ns_qr)
    extent <- xml2::xml_find_first(posicion, "wp:extent", .ns_qr)
    ancho <- suppressWarnings(as.numeric(xml2::xml_attr(extent, "cx")))
    alto <- suppressWarnings(as.numeric(xml2::xml_attr(extent, "cy")))
    caja <- xml2::xml_find_first(forma, "wps:txbx/w:txbxContent", .ns_qr)
    if (inherits(caja, "xml_missing") || is.na(ancho) || is.na(alto) ||
        ancho <= 0 || alto <= 0) {
      stop("Cannot determine the text box or size of this Word QR shape.", call. = FALSE)
    }
    geom <- xml2::xml_find_first(forma, "wps:spPr/a:prstGeom", .ns_qr)
    geometria <- if (inherits(geom, "xml_missing")) "rect" else xml2::xml_attr(geom, "prst")
    lado <- .area_segura_qr(ancho, alto, geometria)

    # For ordinary square shapes, draw the image ON the shape, not as a
    # paragraph inside the shape. This avoids Word's implicit inline-picture
    # shrinking and uses the full square INCLUDING the QR quiet zone.
    # "Keep template border and fill" retains the legacy inline method,
    # because an image fill would replace the user's original shape fill.
    if (identical(geometria, "rect") && abs(ancho - alto) <= 360 &&
        !identical(borde, "template")) {
      .formatear_forma_qr(forma, fondo, borde)
      .rellenar_forma_cuadrada_qr(forma, relaciones[idx])
      usados <- c(usados, idx)
      next
    }

    # Non-square/special shapes and "template" mode retain safe inline
    # insertion, with the side limited by their inscribed square.
    cuerpo <- xml2::xml_find_first(forma, "wps:bodyPr", .ns_qr)
    if (inherits(cuerpo, "xml_missing")) {
      cuerpo <- xml2::xml_add_child(forma, "wps:bodyPr")
    }
    for (atr in c("lIns", "rIns", "tIns", "bIns")) {
      xml2::xml_set_attr(cuerpo, atr, "0")
    }
    xml2::xml_set_attr(cuerpo, "anchor", "ctr")
    .centrar_parrafo_qr(caja)
    .formatear_forma_qr(forma, fondo, borde)
    usados <- c(usados, .insertar_qr_inline(caja, relaciones, lado, contador))
  }

  # Legacy VML uses its existing image fill approach for SQUARE shapes only.
  # DrawingML nested inside VML text boxes is inconsistently rendered by
  # converters, so a rectangle must fail explicitly rather than distort QR.
  # Word stores some modern shapes twice: mc:Choice (DrawingML) and
  # mc:Fallback (VML). Process both representations as ONE logical QR.
  # In particular, Word-generated square text boxes often use v:rect,
  # not v:shape, in the fallback branch. Leaving that marker behind would
  # make .insertar_qr_inline() draw an unrelated 3 cm QR in the fallback.
  formas_vml <- xml2::xml_find_all(
    xml,
    "//v:shape[.//w:t] | //v:rect[.//w:t] | //v:roundrect[.//w:t] | //v:oval[.//w:t]",
    .ns_qr
  )
  for (forma in formas_vml) {
    texto <- paste(xml2::xml_text(xml2::xml_find_all(forma, ".//w:t", .ns_qr)), collapse = "")
    if (!grepl("@@CHQR", texto, fixed = TRUE)) next
    idx <- .indice_qr_de_texto(texto)
    if (is.na(idx) || idx > length(relaciones)) {
      stop("QR marker index is invalid.", call. = FALSE)
    }
    estilo <- xml2::xml_attr(forma, "style")
    if (is.na(estilo)) estilo <- ""
    ancho <- .vml_lado_emu(estilo, "width")
    alto <- .vml_lado_emu(estilo, "height")
    if (abs(ancho - alto) > 254) {
      stop("VML rectangular QR shapes are not supported without distortion. ",
           "Use a modern Word shape or a square VML shape.", call. = FALSE)
    }
    # Preserve VML dimensions and position; apply QR appearance if requested.
    .formatear_vml_qr(forma, fondo, borde)
    xml2::xml_remove(xml2::xml_find_all(forma,
      "./v:textbox | ./v:imagedata | ./v:fill", .ns_qr))
    xml2::xml_add_child(forma, xml2::read_xml(sprintf(
      '<v:imagedata %s r:id="%s" title="Chasqui QR"/>',
      .ns_qr_xml, relaciones[idx])))
    usados <- c(usados, idx)
  }
  unique(usados)
}

# Inspect the SOURCE template (before replacement). This is a presentation
# hint for Shiny, not a replacement for the OOXML insertion logic.
# Markers within mc:Choice and mc:Fallback both count as a single shape use.
.ubicaciones_qr_plantilla <- function(plantilla, campos_qr = NULL) {
  tipos <- list(en_forma = FALSE, fuera_forma = FALSE)
  if (!is.character(plantilla) || length(plantilla) != 1L ||
      is.na(plantilla) || !file.exists(plantilla)) return(tipos)
  dir <- tempfile("chasqui_qr_layout_")
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  zip::unzip(plantilla, exdir = dir)
  tiene_qr <- function(nodos) {
    if (!length(nodos)) return(FALSE)
    txt <- paste(xml2::xml_text(nodos), collapse = "")
    matches <- regmatches(txt, gregexpr(.patron_campo, txt, perl = TRUE))[[1L]]
    if (!length(matches)) return(FALSE)
    nombres <- sub(.patron_campo, "\\1", matches, perl = TRUE)
    if (is.null(campos_qr)) any(es_campo_qr(nombres))
    else any(normalizar_nombre(nombres) %in% normalizar_nombre(campos_qr))
  }
  for (f in .partes_texto(dir)) {
    xml <- xml2::read_xml(f)
    formas <- xml2::xml_find_all(
      xml, "//wps:wsp | //v:shape | //v:rect | //v:roundrect | //v:oval",
      .ns_qr
    )
    if (any(vapply(formas, function(x) tiene_qr(xml2::xml_find_all(
      x, ".//w:t", .ns_qr)), logical(1L)))) tipos$en_forma <- TRUE

    # Read only runs belonging to the paragraph itself: a paragraph that
    # CONTAINS a drawing must not inherit the nested text box's markers.
    ps <- xml2::xml_find_all(xml, paste0(
      "//w:p[not(ancestor::wps:wsp) and not(ancestor::v:shape)",
      " and not(ancestor::v:rect) and not(ancestor::v:roundrect)",
      " and not(ancestor::v:oval)]"), .ns_qr)
    if (any(vapply(ps, function(x) tiene_qr(xml2::xml_find_all(
      x, "./w:r/w:t | ./w:hyperlink/w:r/w:t", .ns_qr)), logical(1L)))) {
      tipos$fuera_forma <- TRUE
    }
    if (tipos$en_forma && tipos$fuera_forma) break
  }
  tipos
}

.insertar_qr_inline <- function(xml, relaciones, lado_emu, contador = .contador_dibujos(xml)) {
  usados <- integer()
  nodos <- xml2::xml_find_all(xml, ".//w:t", .ns_qr)
  for (nodo in nodos) {
    t <- nodo
    repeat {
      s <- xml2::xml_text(t)
      m <- regexec(.marca_qr, s)[[1]]
      if (m[1] == -1L) break
      tam <- attr(m, "match.length")
      idx <- as.integer(substr(s, m[2], m[2] + tam[2] - 1L))
      if (is.na(idx) || idx > length(relaciones)) stop("QR marker index is invalid.", call. = FALSE)
      antes <- substr(s, 1, m[1] - 1L)
      despues <- substr(s, m[1] + tam[1], nchar(s))
      original <- xml2::xml_parent(t)
      xml2::xml_set_text(t, antes)
      xml2::xml_set_attr(t, "xml:space", "preserve")
      dibujo <- xml2::xml_add_sibling(original,
        xml2::read_xml(.xml_run_qr(relaciones[idx], lado_emu,
                                  .nuevo_id_dibujo(contador))), .where = "after")
      usados <- c(usados, idx)
      if (!nzchar(despues)) break
      nuevo <- xml2::read_xml(sprintf('<w:r %s><w:t xml:space="preserve"/></w:r>', .ns_qr_xml))
      rpr <- xml2::xml_find_first(original, "w:rPr", .ns_qr)
      if (!inherits(rpr, "xml_missing")) xml2::xml_add_child(nuevo, rpr, .where = 0)
      texto <- xml2::xml_find_first(nuevo, "w:t", .ns_qr)
      xml2::xml_set_text(texto, despues)
      r <- xml2::xml_add_sibling(dibujo, nuevo, .where = "after")
      t <- xml2::xml_find_first(r, "w:t", .ns_qr)
    }
  }
  unique(usados)
}

.registrar_qr_parte <- function(dir, parte, qr, relaciones, indices) {
  relf <- .archivo_rels(dir, parte)
  dir.create(dirname(relf), recursive = TRUE, showWarnings = FALSE)
  if (file.exists(relf)) {
    rel <- xml2::read_xml(relf)
  } else {
    rel <- xml2::read_xml(paste0(
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"/>'))
  }
  for (i in unique(indices)) {
    xml2::xml_add_child(rel, xml2::read_xml(sprintf(paste0(
      '<Relationship xmlns="http://schemas.openxmlformats.org/package/2006/relationships" ',
      'Id="%s" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" ',
      'Target="media/%s"/>'), relaciones[i], qr[[i]]$archivo)))
  }
  xml2::write_xml(rel, relf)
}

.registrar_tipo_png <- function(dir) {
  f <- file.path(dir, "[Content_Types].xml")
  xml <- xml2::read_xml(f)
  existentes <- xml2::xml_find_all(xml, "//*[local-name()='Default']")
  ext <- tolower(xml2::xml_attr(existentes, "Extension"))
  if (!"png" %in% ext) {
    xml2::xml_add_child(xml, xml2::read_xml(paste0(
      '<Default xmlns="http://schemas.openxmlformats.org/package/2006/content-types" ',
      'Extension="png" ContentType="image/png"/>')))
    xml2::write_xml(xml, f)
  }
}
