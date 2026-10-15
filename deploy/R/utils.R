`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.na(a))) b else a

.patron_campo <- "\\{\\{\\s*([^{}]+?)\\s*\\}\\}"

normalizar_nombre <- function(x) {
  x <- as.character(x)
  x <- chartr("\u00e1\u00e9\u00ed\u00f3\u00fa\u00fc\u00f1\u00c1\u00c9\u00cd\u00d3\u00da\u00dc\u00d1",
              "aeiouunaeiouun", x)
  x <- tolower(trimws(x))
  x <- gsub("[^a-z0-9]+", "_", x)
  gsub("^_+|_+$", "", x)
}

fecha_es <- function(x, formato = c("largo", "corto")) {
  formato <- match.arg(formato)
  meses <- c("enero", "febrero", "marzo", "abril", "mayo", "junio", "julio",
             "agosto", "septiembre", "octubre", "noviembre", "diciembre")
  if (is.character(x)) x <- as.Date(x)
  x <- as.Date(x)
  d <- as.integer(format(x, "%d")); m <- as.integer(format(x, "%m")); a <- format(x, "%Y")
  out <- if (formato == "largo") paste0(d, " de ", meses[m], " de ", a) else format(x, "%d/%m/%Y")
  out[is.na(x)] <- ""
  out
}

campos_en_texto <- function(texto) {
  m <- regmatches(texto, gregexpr(.patron_campo, texto, perl = TRUE))
  m <- unlist(m)
  if (!length(m)) return(character())
  unique(normalizar_nombre(sub(.patron_campo, "\\1", m, perl = TRUE)))
}

rellenar_texto <- function(texto, valores) {
  valores <- as.list(valores)
  names(valores) <- normalizar_nombre(names(valores))
  vapply(texto, function(t) {
    m <- gregexpr(.patron_campo, t, perl = TRUE)
    ms <- regmatches(t, m)[[1]]
    if (!length(ms)) return(t)
    for (campo in unique(ms)) {
      clave <- normalizar_nombre(sub(.patron_campo, "\\1", campo, perl = TRUE))
      val <- valores[[clave]]
      val <- if (is.null(val) || is.na(val)) "" else as.character(val)
      t <- gsub(campo, val, t, fixed = TRUE)
    }
    t
  }, character(1), USE.NAMES = FALSE)
}

limpiar_archivo <- function(x, max = 90) {
  x <- gsub("[\\\\/:*?\"<>|\r\n\t]+", " ", x)
  x <- gsub("\\s+", "_", trimws(x))
  x <- gsub("_+", "_", x)
  x <- substr(x, 1, max)
  if (!nzchar(x)) x <- "documento"
  x
}

nombres_unicos <- function(x) {
  out <- x
  vistos <- list()
  for (i in seq_along(x)) {
    k <- tolower(x[i]); n <- (vistos[[k]] %||% 0) + 1; vistos[[k]] <- n
    if (n > 1) out[i] <- paste0(x[i], "_", n)
  }
  out
}
