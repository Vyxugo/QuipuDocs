# Phase 4: Excel embedded images placed IN cells (not floating DrawingML).
# All lookups follow OOXML references. No image is matched by media filename
# order and no binary is extracted while importing a worksheet.

.xlsx_partes <- function(archivo, max_partes = 12000L) {
  inv <- utils::unzip(archivo, list = TRUE)
  if (nrow(inv) > max_partes || anyDuplicated(inv$Name) ||
      any(grepl("(^/|\\\\|(^|/)\\.\\.?(/|$)|[[:cntrl:]])", inv$Name)) ||
      any(!is.finite(inv$Length)) || any(inv$Length < 0))
    stop("Invalid or unsafe Excel archive.", call. = FALSE)
  stats::setNames(as.double(inv$Length), inv$Name)
}

.xlsx_abrir_parte <- function(archivo, inventario, parte, max_bytes = 8e6) {
  tam <- inventario[parte]
  if (length(tam) != 1L || is.na(tam) || tam > max_bytes)
    stop("An Excel XML part is missing or exceeds the size limit.", call. = FALSE)
  con <- unz(archivo, parte, open = "rb")
  on.exit(close(con), add = TRUE)
  bytes <- readBin(con, "raw", n = as.integer(tam) + 1L)
  if (length(bytes) != tam) stop("An Excel part is truncated.", call. = FALSE)
  xml2::read_xml(bytes, options = "NONET")
}

.xlsx_ruta_relativa <- function(origen, destino) {
  if (length(destino) != 1L || is.na(destino) || !nzchar(destino) || grepl("^[A-Za-z][A-Za-z0-9+.-]*:", destino) ||
      grepl("[?#\\\\]", destino)) return(NA_character_)
  trozos <- if (startsWith(destino, "/")) character() else
    strsplit(dirname(origen), "/", fixed = TRUE)[[1L]]
  for (p in strsplit(sub("^/", "", destino), "/", fixed = TRUE)[[1L]]) {
    if (p %in% c("", ".")) next
    if (p == "..") {
      if (!length(trozos)) return(NA_character_)
      trozos <- trozos[-length(trozos)]
    } else trozos <- c(trozos, p)
  }
  ruta <- paste(trozos, collapse = "/")
  if (!startsWith(ruta, "xl/") || grepl("(^|/)\\.\\.(/|$)", ruta))
    return(NA_character_)
  ruta
}

.xlsx_atributo <- function(n, nombre) {
  if (inherits(n, "xml_missing")) return(NA_character_)
  at <- xml2::xml_attrs(n)
  if (nombre %in% names(at)) return(unname(at[[nombre]]))
  k <- which(sub("^.*:", "", names(at)) == nombre)
  if (length(k) == 1L) unname(at[[k]]) else NA_character_
}

.xlsx_hijos <- function(n, etiqueta) {
  xml2::xml_find_all(n, paste0("./*[local-name()='", etiqueta, "']"))
}
.xlsx_desc <- function(n, etiqueta) {
  xml2::xml_find_all(n, paste0(".//*[local-name()='", etiqueta, "']"))
}
.xlsx_indice <- function(v, n, base = 0L) {
  i <- suppressWarnings(as.integer(v))
  if (length(i) != 1L || is.na(i) || i < base || i - base >= n)
    return(NA_integer_)
  i - base + 1L
}

.xlsx_relaciones <- function(archivo, partes, parte_rels, origen) {
  if (!parte_rels %in% names(partes)) return(character())
  rel <- .xlsx_abrir_parte(archivo, partes, parte_rels)
  registros <- .xlsx_desc(rel, "Relationship")
  ids <- vapply(registros, .xlsx_atributo, character(1), "Id")
  dest <- vapply(registros, function(x) {
    if (identical(.xlsx_atributo(x, "TargetMode"), "External")) return(NA_character_)
    .xlsx_ruta_relativa(origen, .xlsx_atributo(x, "Target"))
  }, character(1))
  stats::setNames(dest, ids)
}

.xlsx_nombre_hoja <- function(archivo, partes, hoja) {
  book <- .xlsx_abrir_parte(archivo, partes, "xl/workbook.xml")
  hojas <- .xlsx_desc(book, "sheet")
  nombres <- vapply(hojas, .xlsx_atributo, character(1), "name")
  ind <- if (is.numeric(hoja)) .xlsx_indice(hoja, length(hojas), base = 1L) else
    match(as.character(hoja), nombres)
  if (length(ind) != 1L || is.na(ind)) stop("Excel sheet not found.", call. = FALSE)
  rels <- .xlsx_relaciones(archivo, partes, "xl/_rels/workbook.xml.rels", "xl/workbook.xml")
  id <- .xlsx_atributo(hojas[[ind]], "id")
  ruta <- unname(rels[id])
  if (length(ruta) != 1L || is.na(ruta) || !ruta %in% names(partes))
    stop("Excel worksheet relationship is invalid.", call. = FALSE)
  list(sheet = nombres[[ind]], path = ruta)
}

.xlsx_columna_indice <- function(celda) {
  if (length(celda) != 1L || is.na(celda)) return(NA_integer_)
  letras <- sub("[0-9]+$", "", celda)
  if (!grepl("^[A-Z]{1,3}$", letras)) return(NA_integer_)
  n <- 0L
  for (i in utf8ToInt(letras)) n <- n * 26L + i - utf8ToInt("A") + 1L
  if (n > 16384L) NA_integer_ else n
}
.xlsx_columna_letras <- function(n) {
  s <- ""
  while (n > 0L) { n <- n - 1L; s <- paste0(LETTERS[n %% 26L + 1L], s); n <- n %/% 26L }
  s
}

.xlsx_rich_index <- function(archivo, partes) {
  if (!"xl/metadata.xml" %in% names(partes)) return(list())
  meta <- .xlsx_abrir_parte(archivo, partes, "xl/metadata.xml")
  tipos <- .xlsx_desc(meta, "metadataType")
  tnames <- vapply(tipos, .xlsx_atributo, character(1), "name")
  futuros <- .xlsx_desc(meta, "futureMetadata")
  futuros <- futuros[vapply(futuros, function(x)
    identical(.xlsx_atributo(x, "name"), "XLRICHVALUE"), logical(1))]
  if (!length(futuros)) return(list())
  rich_blocks <- .xlsx_hijos(futuros[[1L]], "bk")
  valor <- .xlsx_desc(meta, "valueMetadata")
  if (!length(valor)) return(list())
  bloques <- .xlsx_hijos(valor[[1L]], "bk")
  salida <- rep(NA_integer_, length(bloques))
  for (i in seq_along(bloques)) {
    rc <- .xlsx_hijos(bloques[[i]], "rc")
    if (!length(rc)) next
    # MetadataTypes is one-based, futureMetadata bk references are zero-based.
    idx_tipo <- .xlsx_indice(.xlsx_atributo(rc[[1L]], "t"), length(tnames), 1L)
    if (is.na(idx_tipo) || tnames[[idx_tipo]] != "XLRICHVALUE") next
    idx_bk <- .xlsx_indice(.xlsx_atributo(rc[[1L]], "v"), length(rich_blocks))
    if (is.na(idx_bk)) next
    rvb <- .xlsx_desc(rich_blocks[[idx_bk]], "rvb")
    if (!length(rvb)) next
    salida[[i]] <- suppressWarnings(as.integer(.xlsx_atributo(rvb[[1L]], "i")))
  }
  salida
}

.xlsx_tabla_rich <- function(archivo, partes) {
  candidatos <- grep("^xl/richData/(rd)?richvalue[0-9]*\\.xml$", names(partes),
                     value = TRUE, ignore.case = TRUE)
  candidatos <- candidatos[!grepl("structure|types|rel", candidatos, ignore.case = TRUE)]
  if (!length(candidatos)) return(list())
  rvfile <- candidatos[[1L]]
  vals <- .xlsx_desc(.xlsx_abrir_parte(archivo, partes, rvfile), "rv")
  if (!length(vals)) return(list())
  structs_name <- grep("^xl/richData/(rd)?richvalue(s)?structure[0-9]*\\.xml$",
                        names(partes), value = TRUE, ignore.case = TRUE)
  structures <- if (length(structs_name))
    .xlsx_desc(.xlsx_abrir_parte(archivo, partes, structs_name[[1L]]), "s") else list()
  # The older richValue schema can use rv/@type with an explicit
  # com.microsoft.excel.image type and <v kind="rel"> relationship slot.
  tipos_file <- grep("^xl/richData/richValueTypes[0-9]*\\.xml$", names(partes),
                     value = TRUE, ignore.case = TRUE)
  tipos <- if (length(tipos_file))
    .xlsx_desc(.xlsx_abrir_parte(archivo, partes, tipos_file[[1L]]), "type") else list()
  relfile <- grep("^xl/richData/richValueRel[0-9]*\\.xml$", names(partes),
                  value = TRUE, ignore.case = TRUE)
  if (!length(relfile)) return(list())
  relfile <- relfile[[1L]]
  slots <- .xlsx_desc(.xlsx_abrir_parte(archivo, partes, relfile), "rel")
  rel_dir <- dirname(relfile)
  rel_name <- basename(relfile)
  relpath <- paste0(rel_dir, "/_rels/", rel_name, ".rels")
  relations <- .xlsx_relaciones(archivo, partes, relpath, relfile)
  targets <- vapply(slots, function(x) {
    id <- .xlsx_atributo(x, "id")
    if (!id %in% names(relations)) NA_character_ else unname(relations[[id]])
  }, character(1))
  rich <- rep(NA_character_, length(vals))
  for (i in seq_along(vals)) {
    elem <- vals[[i]]
    s <- .xlsx_indice(.xlsx_atributo(elem, "s"), length(structures))
    v <- .xlsx_hijos(elem, "v")
    if (!is.na(s)) {
      structure <- structures[[s]]
      if (!identical(.xlsx_atributo(structure, "t"), "_localImage")) next
      keys <- .xlsx_hijos(structure, "k")
      nombres <- vapply(keys, .xlsx_atributo, character(1), "n")
      pos <- which(nombres == "_rvRel:LocalImageIdentifier")
    } else {
      # Legacy richValue uses type="0", and a schema member named imageRel.
      # Require an actual image type; a generic rich value must not match.
      code <- .xlsx_atributo(elem, "type")
      match_type <- which(vapply(tipos, function(t)
        identical(.xlsx_atributo(t, "id"), code) &&
          identical(.xlsx_atributo(t, "name"), "com.microsoft.excel.image"), logical(1)))
      if (length(match_type) != 1L) next
      pos <- which(vapply(v, function(item)
        identical(.xlsx_atributo(item, "kind"), "rel"), logical(1)))
    }
    if (length(pos) != 1L || pos > length(v)) next
    slot <- .xlsx_indice(xml2::xml_text(v[[pos]]), length(targets))
    if (!is.na(slot)) rich[[i]] <- targets[[slot]]
  }
  rich
}

.xlsx_celdas_imagen <- function(archivo, partes, ruta_hoja) {
  sh <- .xlsx_abrir_parte(archivo, partes, ruta_hoja, max_bytes = 50e6)
  cells <- .xlsx_desc(sh, "c")
  coords <- vapply(cells, .xlsx_atributo, character(1), "r")
  col <- vapply(coords, .xlsx_columna_indice, integer(1))
  row <- suppressWarnings(as.integer(sub("^[A-Z]+", "", coords)))
  valid <- !is.na(col) & !is.na(row) & row > 0L & row < 1048577L
  # The explicit range retains rows whose only meaningful content is a cell image.
  rows <- row[valid]
  cols <- col[valid]
  row_start <- if (length(rows)) min(rows) else 1L
  rango <- if (length(rows)) paste0("A", row_start, ":", .xlsx_columna_letras(max(cols)), max(rows)) else NULL
  vm <- vapply(cells, .xlsx_atributo, character(1), "vm")
  image_candidates <- which(valid & !is.na(vm) & nzchar(vm))
  list(range = rango, first = row_start, cells = coords[image_candidates],
       row = row[image_candidates], column = col[image_candidates], vm = vm[image_candidates])
}

#' Inspect embedded images placed inside Excel cells
#'
#' Follows worksheet `vm` metadata through rich values and OOXML relationships,
#' without guessing which cell belongs to image1.png. Only .xlsx/.xlsm files
#' with supported Excel rich-data images are recognized. Floating pictures and
#' IMAGE() links without locally embedded media are not extracted.
#'
#' @param archivo Path to an Excel workbook.
#' @param hoja Sheet name or 1-based index.
#' @param extraer Whether to extract verified image bytes on demand.
#' @param cache_dir An existing image cache from `crear_cache_imagenes()`; needed
#'   for `extraer=TRUE`. The caller owns cache cleanup.
#' @return A data.frame with one row per recognized in-cell image, preserving
#'   `source`, `sheet`, `cell`, Excel `row` and `column`, `resource_id`,
#'   `media_part`, `mime`,
#'   `local_path`, `width`, `height`, `status` and `error`. Without extraction,
#'   `status` is `available` and `local_path` is missing.
#' @export
leer_imagenes_excel <- function(archivo, hoja = 1, extraer = FALSE, cache_dir = NULL) {
  salida <- data.frame(source = character(), sheet = character(), cell = character(),
                       row = integer(), column = integer(), resource_id = character(),
                       media_part = character(), mime = character(),
                       local_path = character(), width = integer(), height = integer(),
                       status = character(), error = character(), stringsAsFactors = FALSE)
  if (!file.exists(archivo)) stop("Excel file not found.", call. = FALSE)
  if (!tolower(tools::file_ext(archivo)) %in% c("xlsx", "xlsm"))
    stop("Embedded cell images require .xlsx or .xlsm.", call. = FALSE)
  if (isTRUE(extraer)) .comprobar_cache_imagenes(cache_dir)
  partes <- .xlsx_partes(archivo)
  loc <- .xlsx_nombre_hoja(archivo, partes, hoja)
  candidatos <- .xlsx_celdas_imagen(archivo, partes, loc$path)
  indices <- .xlsx_rich_index(archivo, partes)
  rich <- .xlsx_tabla_rich(archivo, partes)
  if (!length(candidatos$vm) || !length(indices) || !length(rich)) {
    attr(salida, "excel_range") <- candidatos$range
    attr(salida, "excel_header_row") <- candidatos$first
    return(salida)
  }
  for (i in seq_along(candidatos$vm)) {
    ix_meta <- .xlsx_indice(candidatos$vm[[i]], length(indices), base = 1L)
    if (is.na(ix_meta) || is.na(indices[[ix_meta]])) next
    ix_rich <- .xlsx_indice(indices[[ix_meta]], length(rich))
    if (is.na(ix_rich)) next
    media <- rich[[ix_rich]]
    if (is.na(media)) next # Ordinary rich metadata is not an image.
    valid <- media %in% names(partes) && startsWith(media, "xl/media/") &&
      grepl("\\.(png|jpe?g|webp)$", media, ignore.case = TRUE)
    id <- paste0(loc$sheet, "!", candidatos$cells[[i]])
    rec <- list(source = "excel", sheet = loc$sheet, cell = candidatos$cells[[i]],
                row = candidatos$row[[i]], column = candidatos$column[[i]],
                resource_id = id, media_part = media,
                mime = NA_character_, local_path = NA_character_,
                width = NA_integer_, height = NA_integer_,
                status = if (valid) "available" else "error",
                error = if (valid) NA_character_ else "Embedded image relationship is missing or unsupported.")
    if (valid && isTRUE(extraer)) {
      extraida <- tryCatch(.xlsx_extraer_media(archivo, partes, media, cache_dir),
                          error = function(e) list(status = "error", error = conditionMessage(e)))
      rec[names(extraida)] <- extraida
    }
    salida[nrow(salida) + 1L, ] <- rec
  }
  attr(salida, "excel_range") <- candidatos$range
  attr(salida, "excel_header_row") <- candidatos$first
  salida
}

.xlsx_extraer_media <- function(archivo, partes, media, cache_dir, max_bytes = 15e6) {
  tam <- partes[[media]]
  if (!is.finite(tam) || tam <= 0 || tam > max_bytes)
    stop("Embedded image exceeds the size limit.", call. = FALSE)
  # Cache identity includes workbook bytes and the full normalized OOXML part.
  id <- paste0(unname(tools::md5sum(archivo)), "_", gsub("[^a-zA-Z0-9]", "_", media))
  ext <- tolower(tools::file_ext(media))
  destino <- file.path(cache_dir, paste0(id, ".", ext))
  if (!file.exists(destino)) {
    con <- unz(archivo, media, open = "rb")
    on.exit(close(con), add = TRUE)
    raw <- readBin(con, "raw", n = as.integer(tam) + 1L)
    if (length(raw) != tam) stop("Embedded image is truncated.", call. = FALSE)
    tmp <- tempfile(tmpdir = cache_dir)
    on.exit(unlink(tmp), add = TRUE)
    writeBin(raw, tmp)
    tipo <- .tipo_imagen_firma(tmp)
    esperado <- switch(ext, jpg = "image/jpeg", jpeg = "image/jpeg",
                       png = "image/png", webp = "image/webp", NA_character_)
    if (!identical(tipo, esperado)) stop("Embedded image MIME does not match file bytes.", call. = FALSE)
    medidas <- .dimensionar_imagen(tmp, tipo)
    # Decode a bounded image to catch truncated or corrupted payloads.
    magick::image_read(tmp)
    if (!file.copy(tmp, destino)) stop("Embedded image could not be cached.", call. = FALSE)
  } else {
    tipo <- .tipo_imagen_firma(destino)
    if (is.na(tipo)) stop("Cached embedded image is invalid.", call. = FALSE)
    medidas <- .dimensionar_imagen(destino, tipo)
  }
  list(mime = tipo, local_path = destino,
       width = unname(medidas[["width"]]), height = unname(medidas[["height"]]),
       status = "ok", error = NA_character_)
}
