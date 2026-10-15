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

.reemplazar_parrafo <- function(p, valores, qr = list()) {
  .reemplazar_en_parrafo(p,
    localizar = function(txt) {
      if (!grepl("{{", txt, fixed = TRUE)) return(.sin_loc())
      m <- gregexpr(.patron_campo, txt, perl = TRUE)[[1]]
      if (m[1] == -1) return(.sin_loc())
      list(ini = as.integer(m), largo = attr(m, "match.length"))
    },
    valor_de = function(campo) {
      clave <- normalizar_nombre(sub(.patron_campo, "\\1", campo, perl = TRUE))
      if (!is.null(qr[[clave]])) return(paste0("@@CHQR", qr[[clave]], "@@"))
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

.ns_xml <- paste0('xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" ',
                  'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" ',
                  'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" ',
                  'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture" ',
                  'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"')

.xml_run_qr <- function(idx, lado_emu, id) {
  sprintf(paste0('<w:r %s><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0">',
    '<wp:extent cx="%d" cy="%d"/><wp:docPr id="%d" name="QR %d"/>',
    '<wp:cNvGraphicFramePr><a:graphicFrameLocks noChangeAspect="1"/></wp:cNvGraphicFramePr>',
    '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">',
    '<pic:pic><pic:nvPicPr><pic:cNvPr id="%d" name="chasqui_qr%d.png"/><pic:cNvPicPr/></pic:nvPicPr>',
    '<pic:blipFill><a:blip r:embed="rIdChQR%d"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>',
    '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="%d" cy="%d"/></a:xfrm>',
    '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic>',
    '</a:graphicData></a:graphic></wp:inline></w:drawing></w:r>'),
    .ns_xml, lado_emu, lado_emu, id, idx, id, idx, idx, lado_emu, lado_emu)
}

.insertar_qr <- function(xml, lado_emu) {
  tok <- "@@CHQR([0-9]+)@@"
  tn <- xml2::xml_find_all(xml, "//w:t", .ns_w)
  if (!length(tn)) return(0L)
  hay <- which(grepl(tok, xml2::xml_text(tn)))
  n <- 0L
  for (k in hay) {
    t <- tn[[k]]
    repeat {
      s <- xml2::xml_text(t)
      m <- regexec(tok, s)[[1]]
      if (m[1] == -1) break
      lg <- attr(m, "match.length")
      idx <- as.integer(substr(s, m[2], m[2] + lg[2] - 1))
      antes <- substr(s, 1, m[1] - 1)
      despues <- substr(s, m[1] + lg[1], nchar(s))
      r <- xml2::xml_parent(t)
      xml2::xml_set_text(t, antes)
      xml2::xml_set_attr(t, "xml:space", "preserve")
      n <- n + 1L
      xml2::xml_add_sibling(r, xml2::read_xml(.xml_run_qr(idx, lado_emu, 9000L + n)), .where = "after")
      corrida_qr <- xml2::xml_find_first(r, "following-sibling::w:r[1]", .ns_w)
      if (!nzchar(despues)) break
      nueva <- xml2::read_xml(sprintf('<w:r %s><w:t xml:space="preserve"></w:t></w:r>', .ns_xml))
      rpr <- xml2::xml_find_first(r, "w:rPr", .ns_w)
      if (!inherits(rpr, "xml_missing")) xml2::xml_add_child(nueva, rpr, .where = 0)
      xml2::xml_set_text(xml2::xml_find_first(nueva, "w:t", .ns_w), despues)
      xml2::xml_add_sibling(corrida_qr, nueva, .where = "after")
      t <- xml2::xml_find_first(corrida_qr, "following-sibling::w:r[1]/w:t", .ns_w)
    }
  }
  n
}

.leer_texto <- function(f) {
  x <- rawToChar(readBin(f, "raw", file.info(f)$size)); Encoding(x) <- "UTF-8"; x
}
.escribir_texto <- function(x, f) {
  con <- file(f, "wb"); on.exit(close(con)); writeBin(charToRaw(enc2utf8(x)), con)
}

.registrar_qr <- function(dir, indices) {
  rels <- file.path(dir, "word", "_rels", "document.xml.rels")
  x <- .leer_texto(rels)
  nuevas <- paste0(sprintf('<Relationship Id="rIdChQR%d" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/chasqui_qr%d.png"/>',
                           indices, indices), collapse = "")
  .escribir_texto(sub("</Relationships>", paste0(nuevas, "</Relationships>"), x, fixed = TRUE), rels)
  ct <- file.path(dir, "[Content_Types].xml")
  y <- .leer_texto(ct)
  if (!grepl('Extension="png"', y, fixed = TRUE))
    .escribir_texto(sub("(<Types[^>]*>)", '\\1<Default Extension="png" ContentType="image/png"/>', y), ct)
}

rellenar_docx <- function(plantilla, valores, salida, qr_tam_cm = 3) {
  valores <- as.list(valores)
  names(valores) <- normalizar_nombre(names(valores))
  tmp <- tempfile("chasqui_"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE))
  zip::unzip(plantilla, exdir = tmp)

  qr <- list()
  for (k in names(valores)[es_campo_qr(names(valores))]) {
    v <- valores[[k]]
    if (is.null(v) || length(v) != 1 || is.na(v) || !nzchar(trimws(as.character(v)))) next
    i <- length(qr) + 1L
    ok <- tryCatch({ generar_qr(as.character(v), file.path(tmp, "word", "media", sprintf("chasqui_qr%d.png", i)), tam = 400); TRUE },
                   error = function(e) { warning("QR field {{", k, "}} left empty: ", conditionMessage(e), call. = FALSE); FALSE })
    if (ok) qr[[k]] <- i
  }
  valores_sin_qr <- valores
  valores_sin_qr[es_campo_qr(names(valores_sin_qr))] <- ""

  doc <- file.path(tmp, "word", "document.xml")
  usados <- 0L
  for (f in .partes_texto(tmp)) {
    xml <- xml2::read_xml(f)
    es_doc <- identical(normalizePath(f), normalizePath(doc))
    for (p in xml2::xml_find_all(xml, "//w:p", .ns_w))
      .reemplazar_parrafo(p, if (es_doc) valores else valores_sin_qr, if (es_doc) qr else list())
    if (es_doc && length(qr)) usados <- .insertar_qr(xml, round(qr_tam_cm * 360000))
    xml2::write_xml(xml, f)
  }
  if (usados > 0L) .registrar_qr(tmp, unlist(qr, use.names = FALSE))
  else if (length(qr)) unlink(file.path(tmp, "word", "media", sprintf("chasqui_qr%d.png", seq_along(qr))))

  dir.create(dirname(salida), showWarnings = FALSE, recursive = TRUE)
  salida <- file.path(normalizePath(dirname(salida), mustWork = TRUE), basename(salida))
  if (file.exists(salida)) file.remove(salida)
  archivos <- list.files(tmp, recursive = TRUE, all.files = TRUE, include.dirs = FALSE)
  archivos <- c("[Content_Types].xml", setdiff(archivos, "[Content_Types].xml"))
  zip::zip(salida, files = archivos, root = tmp, mode = "mirror")
  invisible(salida)
}

buscar_soffice <- function() {
  op <- getOption("chasqui.soffice")
  if (!is.null(op) && nzchar(op)) return(op)
  r <- Sys.which(c("soffice", "libreoffice"))
  r <- r[nzchar(r)]
  if (length(r)) return(unname(r[1]))
  cand <- c("C:/Program Files/LibreOffice/program/soffice.exe",
            "C:/Program Files (x86)/LibreOffice/program/soffice.exe",
            "/Applications/LibreOffice.app/Contents/MacOS/soffice")
  cand <- cand[file.exists(cand)]
  if (length(cand)) cand[1] else ""
}

.soffice_convertir <- function(archivos, dir_salida, formato) {
  so <- buscar_soffice()
  if (!nzchar(so)) stop("To do this install LibreOffice (free): https://www.libreoffice.org", call. = FALSE)
  dir.create(dir_salida, showWarnings = FALSE, recursive = TRUE)
  perfil <- tempfile("lo_perfil_"); dir.create(perfil)
  on.exit(unlink(perfil, recursive = TRUE), add = TRUE)
  uri <- paste0("file://", if (.Platform$OS.type == "windows") "/" else "", gsub("\\\\", "/", normalizePath(perfil)))
  args <- c("--headless", paste0("-env:UserInstallation=", uri), "--convert-to", formato,
            "--outdir", shQuote(normalizePath(dir_salida)), shQuote(normalizePath(archivos)))
  env <- if (.Platform$OS.type == "windows") character() else c("LD_LIBRARY_PATH=", "DYLD_LIBRARY_PATH=")
  res <- tryCatch(system2(so, args, stdout = TRUE, stderr = TRUE, env = env),
                  error = function(e) structure(conditionMessage(e), status = 1L))
  salidas <- file.path(dir_salida, paste0(tools::file_path_sans_ext(basename(archivos)), ".", formato))
  list(salidas = salidas[file.exists(salidas)], log = res)
}

docx_a_pdf <- function(archivos, dir_salida = dirname(archivos[1])) {
  r <- .soffice_convertir(archivos, dir_salida, "pdf")
  if (!length(r$salidas)) warning("LibreOffice could not create the PDFs: ", paste(utils::tail(r$log, 3), collapse = " "), call. = FALSE)
  r$salidas
}

docx_a_png <- function(archivo, dir_salida = dirname(archivo)) {
  .soffice_convertir(archivo, dir_salida, "png")$salidas
}

parrafos_docx <- function(plantilla) {
  if (!file.exists(plantilla)) stop("Template not found: ", plantilla, call. = FALSE)
  tmp <- tempfile("chasqui_"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE))
  zip::unzip(plantilla, exdir = tmp)
  .texto_parrafos(xml2::read_xml(file.path(tmp, "word", "document.xml")))
}

vista_html_docx <- function(plantilla, valores) {
  valores <- as.list(valores); names(valores) <- normalizar_nombre(names(valores))
  esc <- function(x) { x <- gsub("&", "&amp;", x, fixed = TRUE); x <- gsub("<", "&lt;", x, fixed = TRUE); gsub(">", "&gt;", x, fixed = TRUE) }
  una <- function(p) {
    m <- gregexpr(.patron_campo, p, perl = TRUE)[[1]]
    if (m[1] == -1) return(esc(p))
    largos <- attr(m, "match.length"); out <- character(); pos <- 1
    for (k in seq_along(m)) {
      if (m[k] > pos) out <- c(out, esc(substr(p, pos, m[k] - 1)))
      campo <- substr(p, m[k], m[k] + largos[k] - 1)
      clave <- normalizar_nombre(sub(.patron_campo, "\\1", campo, perl = TRUE))
      val <- valores[[clave]]; val <- if (is.null(val) || is.na(val)) "" else as.character(val)
      out <- c(out, if (nzchar(val) && es_campo_qr(clave)) sprintf("<mark class=\"qr\">&#9638; QR: %s</mark>", esc(val))
                    else if (nzchar(val)) sprintf("<mark>%s</mark>", gsub("\n", "<br>", esc(val), fixed = TRUE))
                    else sprintf("<mark class=\"vacio\">[%s]</mark>", esc(clave)))
      pos <- m[k] + largos[k]
    }
    if (pos <= nchar(p)) out <- c(out, esc(substr(p, pos, nchar(p))))
    paste(out, collapse = "")
  }
  cuerpo <- vapply(parrafos_docx(plantilla), function(p)
    if (!nzchar(trimws(p))) "<p>&nbsp;</p>" else paste0("<p>", una(p), "</p>"), character(1), USE.NAMES = FALSE)
  paste0("<div class=\"hoja\">", paste(cuerpo, collapse = "\n"), "</div>")
}

vista_previa_docx <- function(plantilla, valores, qr_tam_cm = 3) {
  d <- tempfile("chasqui_vista_"); dir.create(d)
  f <- rellenar_docx(plantilla, valores, file.path(d, "vista.docx"), qr_tam_cm = qr_tam_cm)
  docx_a_png(f, d)
}
