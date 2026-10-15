.MANUAL <- "__manual__"

mapeo_automatico <- function(campos, columnas = NULL) {
  campos <- normalizar_nombre(campos)
  if (is.null(columnas) || !length(columnas)) return(stats::setNames(rep(.MANUAL, length(campos)), campos))
  nc <- normalizar_nombre(columnas)
  idx <- match(campos, nc)
  for (i in which(is.na(idx) & es_campo_qr(campos))) {
    cand <- unique(c(sub("^qr_?", "", campos[i]), "enlace", "enlaces", "link", "links", "url", "web"))
    j <- match(cand[nzchar(cand)], nc); j <- j[!is.na(j)]
    if (length(j)) idx[i] <- j[1]
  }
  stats::setNames(ifelse(is.na(idx), .MANUAL, columnas[idx]), campos)
}

mapear_datos <- function(datos, campos, mapeo) {
  campos <- setdiff(normalizar_nombre(campos), c("hoy", "n"))
  names(mapeo) <- normalizar_nombre(names(mapeo))
  tiene <- !is.null(datos) && nrow(datos) > 0
  m_de <- function(x) { m <- mapeo[[x]]; if (is.null(m)) list(origen = "manual", valor = "") else m }
  usa_col <- function(x) { m <- m_de(x); tiene && identical(m$origen, "columna") && m$valor %in% names(datos) }
  n <- if (tiene && any(vapply(campos, usa_col, logical(1)))) nrow(datos) else 1L
  out <- list()
  for (x in campos) {
    m <- m_de(x)
    out[[x]] <- if (usa_col(x)) as.character(datos[[m$valor]])
                else if (identical(m$origen, "hoy")) rep(fecha_es(Sys.Date()), n)
                else rep(as.character(m$valor %||% ""), n)
  }
  if (!length(out)) out[[".vacio"]] <- rep("", n)
  res <- as.data.frame(out, stringsAsFactors = FALSE, check.names = FALSE)
  if (tiene && nrow(datos) == n) {
    resto <- datos[, !(normalizar_nombre(names(datos)) %in% campos), drop = FALSE]
    if (ncol(resto)) res <- cbind(res, resto)
  }
  rownames(res) <- NULL
  res
}

guardar_config <- function(mapeo, elementos = list(), archivo) {
  jsonlite::write_json(list(version = 1, mapeo = mapeo, elementos = elementos), archivo,
                       auto_unbox = TRUE, pretty = TRUE)
  invisible(archivo)
}

leer_config <- function(archivo) {
  x <- jsonlite::read_json(archivo, simplifyVector = FALSE)
  els <- lapply(x$elementos %||% list(), function(e)
    do.call(diseno_imagen, e[intersect(names(e), names(formals(diseno_imagen)))]))
  list(mapeo = x$mapeo %||% list(), elementos = els)
}
