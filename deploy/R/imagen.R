diseno_imagen <- function(texto, x = 50, y = 50, tam = 24, color = "#000000",
                          alineacion = c("centro", "izquierda", "derecha"),
                          fuente = "serif", negrita = FALSE, cursiva = FALSE, ancho = 0,
                          tipo = c("texto", "qr")) {
  list(texto = texto, x = x, y = y, tam = tam, color = color,
       alineacion = match.arg(alineacion), fuente = fuente,
       negrita = isTRUE(negrita), cursiva = isTRUE(cursiva), ancho = ancho,
       tipo = match.arg(tipo))
}

guardar_diseno <- function(elementos, archivo, imagen = "") {
  jsonlite::write_json(list(imagen = imagen, elementos = elementos), archivo,
                       auto_unbox = TRUE, pretty = TRUE)
  invisible(archivo)
}

leer_diseno <- function(archivo) {
  x <- jsonlite::read_json(archivo, simplifyVector = FALSE)
  els <- x$elementos %||% x
  lapply(els, function(e) do.call(diseno_imagen, e[intersect(names(e), names(formals(diseno_imagen)))]))
}

.fuente_im <- function(f) {
  f <- f %||% "serif"
  windows_mac <- .Platform$OS.type == "windows" || identical(Sys.info()[["sysname"]], "Darwin")
  switch(tolower(f),
         serif = if (windows_mac) "Times New Roman" else "DejaVu Serif",
         sans  = if (windows_mac) "Arial" else "DejaVu Sans",
         mono  = if (windows_mac) "Courier New" else "DejaVu Sans Mono",
         f)
}

.off <- function(x, y) sprintf("%s%d%s%d", ifelse(x < 0, "-", "+"), abs(round(x)), ifelse(y < 0, "-", "+"), abs(round(y)))

renderizar_imagen <- function(fondo, elementos, valores = list(), ancho_salida = NULL) {
  img <- magick::image_read(fondo)
  if (!is.null(ancho_salida)) img <- magick::image_scale(img, as.character(ancho_salida))
  info <- magick::image_info(img); W <- info$width; H <- info$height
  for (el in elementos) {
    txt <- rellenar_texto(el$texto, valores)
    if (!nzchar(trimws(txt))) next
    if (identical(el$tipo %||% "texto", "qr")) {
      lado <- max(24, round((el$tam %||% 100) * W / 1000))
      qr <- tryCatch(generar_qr(txt, tam = lado, color = el$color %||% "#000000"), error = function(e) NULL)
      if (is.null(qr)) next
      img <- magick::image_composite(img, qr, offset = .off(el$x / 100 * W - lado / 2, el$y / 100 * H - lado / 2))
      next
    }
    tam_px <- max(6, (el$tam %||% 24) * W / 1000)
    if ((el$ancho %||% 0) > 0) {
      cpl <- max(8, floor((el$ancho / 100 * W) / (tam_px * 0.5)))
      txt <- paste(unlist(lapply(strsplit(txt, "\n", fixed = TRUE)[[1]], function(l) strwrap(l, width = cpl))), collapse = "\n")
    }
    nlin <- length(strsplit(txt, "\n", fixed = TRUE)[[1]])
    alin <- el$alineacion %||% "centro"
    grav <- switch(alin, izquierda = "west", derecha = "east", "center")
    lienzo <- magick::image_blank(W, ceiling(tam_px * 1.7 * nlin) + 30, color = "none")
    capa <- magick::image_annotate(lienzo, txt, gravity = grav, size = tam_px,
                                   color = el$color %||% "#000000", font = .fuente_im(el$fuente),
                                   weight = if (isTRUE(el$negrita)) 700 else 400,
                                   style = if (isTRUE(el$cursiva)) "italic" else "normal")
    capa <- magick::image_trim(capa)
    ci <- magick::image_info(capa)
    px <- el$x / 100 * W; py <- el$y / 100 * H
    izq <- switch(alin, izquierda = px, derecha = px - ci$width, px - ci$width / 2)
    arr <- py - ci$height / 2
    img <- magick::image_composite(img, capa, offset = .off(izq, arr))
  }
  img
}

imagen_a_pdf <- function(img, archivo) {
  info <- magick::image_info(img)
  ancho_in <- if (info$width >= info$height) 11.69 else 8.27
  alto_in <- ancho_in * info$height / info$width
  grDevices::pdf(archivo, width = ancho_in, height = alto_in, title = "Chasqui")
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::grid.raster(grDevices::as.raster(img), width = grid::unit(1, "npc"),
                    height = grid::unit(1, "npc"), interpolate = TRUE)
  invisible(archivo)
}
