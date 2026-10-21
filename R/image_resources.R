# Phase 3: URL image resources. Network access is always explicit/on demand.
# A resource is a reference to a validated temporary file, never a URL token.

#' Create a private temporary cache for image resources
#'
#' The caller should create one cache per Shiny session (or job) and clean it up
#' when that session ends. Neither importing data nor inferring column types
#' downloads images.
#'
#' @return A private temporary directory path.
#' @export
crear_cache_imagenes <- function() {
  ruta <- tempfile("chasqui_image_cache_")
  if (!dir.create(ruta, mode = "0700", recursive = TRUE)) {
    stop("Could not create the image cache.", call. = FALSE)
  }
  writeLines("chasqui_image_cache_v1", file.path(ruta, ".chasqui_cache"))
  ruta
}

#' Remove a private image cache
#'
#' Only directories created with `crear_cache_imagenes()` are accepted.
#'
#' @param cache_dir Directory returned by `crear_cache_imagenes()`.
#' @return Invisibly `TRUE`.
#' @export
limpiar_cache_imagenes <- function(cache_dir) {
  .comprobar_cache_imagenes(cache_dir)
  unlink(cache_dir, recursive = TRUE)
  invisible(TRUE)
}

.comprobar_cache_imagenes <- function(cache_dir) {
  if (!is.character(cache_dir) || length(cache_dir) != 1L ||
      is.na(cache_dir) || !dir.exists(cache_dir) ||
      !file.exists(file.path(cache_dir, ".chasqui_cache")) ||
      !identical(readLines(file.path(cache_dir, ".chasqui_cache"),
                           warn = FALSE, n = 1L), "chasqui_image_cache_v1")) {
    stop("Invalid Chasqui image cache directory.", call. = FALSE)
  }
  invisible(TRUE)
}

# The heuristic is deliberately distinct from validating the downloaded bytes.
.tipo_url_imagen <- function(x) {
  x <- as.character(x)
  if (length(x) != 1L || is.na(x) || !nzchar(trimws(x))) return("empty")
  x <- trimws(x)
  if (!grepl("^https?://[^[:space:]]+$", x, ignore.case = TRUE)) return("text")
  if (grepl("\\.(png|jpe?g|webp)([?#].*)?$", x, ignore.case = TRUE))
    "image_url" else "web_url"
}

# Validate URL syntax before DNS. Literal addresses, userinfo, unusual ports,
# internal hostnames and ambiguous encoded hosts are intentionally unsupported.
.host_imagen_publico <- function(url) {
  if (!is.character(url) || length(url) != 1L || is.na(url) ||
      nchar(url, type = "bytes") > 4096L || !grepl("^https://", url, ignore.case = TRUE))
    stop("Only public HTTPS image URLs are supported.", call. = FALSE)
  autoridad <- strsplit(sub("^https://", "", url, ignore.case = TRUE),
                        "[/?#]", perl = TRUE)[[1L]][1L]
  if (grepl(":443$", autoridad)) autoridad <- sub(":443$", "", autoridad)
  if (!grepl("^[A-Za-z0-9.-]+$", autoridad) ||
      grepl("(^\\.|\\.$|\\.\\.|^localhost$|\\.(local|localhost|internal|test|invalid)$)",
            autoridad, ignore.case = TRUE))
    stop("The image URL contains an unsupported host.", call. = FALSE)
  etiquetas <- strsplit(autoridad, ".", fixed = TRUE)[[1L]]
  if (length(etiquetas) < 2L || any(nchar(etiquetas) > 63L) ||
      any(!grepl("^[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?$", etiquetas)) ||
      !grepl("[A-Za-z]", utils::tail(etiquetas, 1L)))
    stop("The image URL requires a public DNS hostname.", call. = FALSE)
  tolower(autoridad)
}

# Conservatively block reserved, private, loopback, link-local, documentation,
# broadcast and multicast IPv4 networks; IPv6-only hosts are unsupported in v1.
.ipv4_publica <- function(ip) {
  if (!is.character(ip) || length(ip) != 1L || is.na(ip) ||
      !grepl("^[0-9]{1,3}(\\.[0-9]{1,3}){3}$", ip)) return(FALSE)
  o <- as.integer(strsplit(ip, ".", fixed = TRUE)[[1L]])
  if (anyNA(o) || any(o > 255L)) return(FALSE)
  a <- o[[1L]]; b <- o[[2L]]; c <- o[[3L]]
  if (a == 0L || a == 10L || a == 127L || a >= 224L ||
      (a == 100L && b >= 64L && b <= 127L) ||
      (a == 169L && b == 254L) ||
      (a == 172L && b >= 16L && b <= 31L) ||
      (a == 192L && (b == 168L || (b == 0L && c == 0L) ||
                     (b == 0L && c == 2L))) ||
      (a == 198L && (b == 18L || b == 19L || (b == 51L && c == 100L))) ||
      (a == 203L && b == 0L && c == 113L)) return(FALSE)
  TRUE
}

.dns_imagen_publica <- function(host) {
  ips <- curl::nslookup(host, ipv4_only = TRUE, multiple = TRUE)
  ips <- as.character(ips)
  if (!length(ips) || !all(vapply(ips, .ipv4_publica, logical(1))))
    stop("The image host resolves to a blocked network.", call. = FALSE)
  ips[[1L]]
}

# curl's DNS override pins the checked address for the actual HTTPS request;
# redirects are NOT followed by libcurl and are separately checked again.
.descarga_imagen_https <- function(url, archivo, host, ip, max_bytes, timeout) {
  h <- curl::new_handle(
    followlocation = FALSE, connecttimeout = min(5, timeout),
    timeout = timeout, maxredirs = 0L, proxy = "", noproxy = "*",
    ssl_verifypeer = TRUE, ssl_verifyhost = 2L,
    resolve = paste0(host, ":443:", ip),
    useragent = "chasqui/0.3 (image-resource-reader)"
  )
  con <- file(archivo, open = "wb")
  on.exit(close(con), add = TRUE)
  total <- 0
  excedido <- FALSE
  respuesta <- tryCatch(curl::curl_fetch_stream(url, function(bytes) {
    total <<- total + length(bytes)
    if (total > max_bytes) {
      excedido <<- TRUE
      stop("Image download exceeds the maximum allowed size.", call. = FALSE)
    }
    writeBin(bytes, con)
  }, handle = h), error = function(e) {
    if (excedido) stop("Image download exceeds the maximum allowed size.", call. = FALSE)
    stop("The image URL could not be accessed.", call. = FALSE)
  })
  cab <- curl::parse_headers(respuesta$headers)
  location <- grep("^location:", cab, ignore.case = TRUE, value = TRUE)
  location <- if (length(location)) trimws(sub("^[^:]+:", "", utils::tail(location, 1L))) else NULL
  list(status_code = respuesta$status_code, type = respuesta$type,
       location = location)
}

# Avoid persisting an original URL, which can contain short-lived credentials.
.id_recurso_url <- function(url) {
  t <- tempfile("chasqui_url_id_")
  on.exit(unlink(t), add = TRUE)
  writeBin(charToRaw(enc2utf8(url)), t)
  unname(tools::md5sum(t))
}

# Read only image headers; do not decode an untrusted compressed raster to
# discover dimensions (which could otherwise decompress to huge allocations).
.u32be <- function(x) sum(as.double(as.integer(x)) * c(16777216, 65536, 256, 1))
.u16be <- function(x) sum(as.integer(x) * c(256, 1))
.dimensionar_imagen <- function(archivo, mime, max_pixels = 40000000) {
  con <- file(archivo, "rb")
  on.exit(close(con), add = TRUE)
  valid <- function(w, h) {
    if (!is.finite(w) || !is.finite(h) || w < 1 || h < 1 ||
        w > 15000 || h > 15000 || w * h > max_pixels)
      stop("Image dimensions exceed the supported limits.", call. = FALSE)
    c(width = as.integer(w), height = as.integer(h))
  }
  if (identical(mime, "image/jpeg")) {
    # Read sequentially from SOI; do not pre-read and rewind a buffered
    # binary connection. Each JPEG segment has a bounded 16-bit length.
    inicio <- readBin(con, what = "raw", n = 2L)
    if (!identical(as.integer(inicio), c(255L, 216L)))
      stop("The downloaded file is not a valid JPEG image.", call. = FALSE)
    for (j in seq_len(1000L)) {
      prefijo <- readBin(con, what = "raw", n = 1L)
      if (length(prefijo) != 1L || as.integer(prefijo[[1L]]) != 255L) break
      marcador <- readBin(con, what = "raw", n = 1L)
      while (length(marcador) == 1L && as.integer(marcador[[1L]]) == 255L)
        marcador <- readBin(con, what = "raw", n = 1L)
      if (length(marcador) != 1L) break
      tipo <- as.integer(marcador[[1L]])
      if (tipo %in% c(0x00L, 0xD9L, 0xDAL)) break
      if (tipo == 0x01L || (tipo >= 0xD0L && tipo <= 0xD7L)) next
      tam <- readBin(con, what = "raw", n = 2L)
      if (length(tam) != 2L) break
      longitud <- .u16be(tam)
      if (longitud < 2L) break
      if (tipo %in% c(0xC0L, 0xC1L, 0xC2L, 0xC3L, 0xC5L, 0xC6L,
                      0xC7L, 0xC9L, 0xCAL, 0xCBL, 0xCDL, 0xCEL, 0xCFL)) {
        if (longitud < 7L) break
        # SOF payload: precision (1), height (2), width (2).
        cuerpo <- readBin(con, what = "raw", n = 5L)
        if (length(cuerpo) != 5L) break
        return(valid(.u16be(cuerpo[4:5]), .u16be(cuerpo[2:3])))
      }
      # Consume the whole segment, including EXIF/ICC/APP markers, without
      # seek() on the buffered R file connection.
      salto <- as.integer(longitud - 2L)
      if (length(readBin(con, what = "raw", n = salto)) != salto) break
    }
    stop("JPEG dimensions could not be read.", call. = FALSE)
  }
  bytes <- readBin(con, what = "raw", n = 4096L)
  n <- length(bytes)
  ix <- as.integer(bytes)
  if (identical(mime, "image/png")) {
    if (n < 24L || !identical(ix[1:8], c(137L,80L,78L,71L,13L,10L,26L,10L)) ||
        !identical(rawToChar(bytes[13:16]), "IHDR"))
      stop("The downloaded file is not a valid PNG image.", call. = FALSE)
    return(valid(.u32be(bytes[17:20]), .u32be(bytes[21:24])))
  }
  if (identical(mime, "image/webp")) {
    if (n < 30L || !identical(rawToChar(bytes[1:4]), "RIFF") ||
        !identical(rawToChar(bytes[9:12]), "WEBP"))
      stop("The downloaded file is not a valid WebP image.", call. = FALSE)
    mode <- rawToChar(bytes[13:16])
    if (identical(mode, "VP8X")) {
      w <- sum(ix[25:27] * c(1,256,65536)) + 1
      h <- sum(ix[28:30] * c(1,256,65536)) + 1
    } else if (identical(mode, "VP8L")) {
      if (ix[[21L]] != 47L) stop("Invalid lossless WebP header.", call. = FALSE)
      w <- 1 + ix[[22L]] + bitwShiftL(bitwAnd(ix[[23L]], 63L), 8L)
      h <- 1 + bitwShiftR(ix[[23L]], 6L) + bitwShiftL(ix[[24L]], 4L) +
        bitwShiftL(bitwAnd(ix[[25L]], 15L), 12L)
    } else if (identical(mode, "VP8 ")) {
      if (!identical(ix[24:26], c(157L,1L,42L)))
        stop("Invalid WebP frame header.", call. = FALSE)
      w <- bitwAnd(ix[[27L]] + 256L * ix[[28L]], 16383L)
      h <- bitwAnd(ix[[29L]] + 256L * ix[[30L]], 16383L)
    } else stop("Unsupported WebP header.", call. = FALSE)
    return(valid(w, h))
  }
  stop("Unsupported image media type.", call. = FALSE)
}

.tipo_imagen_firma <- function(archivo) {
  b <- readBin(archivo, "raw", n = 16L)
  if (length(b) >= 8L && identical(as.integer(b[1:8]),
                                    c(137L,80L,78L,71L,13L,10L,26L,10L))) return("image/png")
  if (length(b) >= 3L && identical(as.integer(b[1:3]), c(255L,216L,255L))) return("image/jpeg")
  if (length(b) >= 12L && identical(rawToChar(b[1:4]), "RIFF") &&
      identical(rawToChar(b[9:12]), "WEBP")) return("image/webp")
  NA_character_
}

.recurso_imagen_base <- function(id, cache, estado = "error", error = NULL) {
  list(source = "url", sheet = NULL, cell = NULL, row = NULL, column = NULL,
       resource_id = id, mime = NULL, local_path = NULL,
       width = NULL, height = NULL, status = estado, error = error,
       cache_dir = cache)
}

# Separate core to test DNS/transport without accessing the network.
.resolver_imagen_url_impl <- function(url, cache_dir, max_bytes, timeout,
                                      max_redirects, dns, fetcher) {
  id <- if (is.character(url) && length(url) == 1L && !is.na(url))
    .id_recurso_url(url) else "missing"
  base <- .recurso_imagen_base(id, cache_dir)
  if (!is.character(url) || length(url) != 1L || is.na(url) ||
      !nzchar(trimws(url))) {
    base$status <- "missing"
    base$error <- "Image URL is missing."
    return(base)
  }
  check <- tryCatch({
    .comprobar_cache_imagenes(cache_dir)
    if (!is.numeric(max_bytes) || length(max_bytes) != 1L || is.na(max_bytes) ||
        max_bytes < 1024 || max_bytes > 52428800 ||
        !is.numeric(timeout) || length(timeout) != 1L || is.na(timeout) ||
        timeout < 1 || timeout > 120 ||
        length(max_redirects) != 1L || is.na(max_redirects) ||
        !is.numeric(max_redirects) ||
        max_redirects < 0 || max_redirects > 5 || max_redirects != as.integer(max_redirects))
      stop("Invalid image download limits.", call. = FALSE)
    TRUE
  }, error = function(e) e)
  if (inherits(check, "error")) { base$error <- conditionMessage(check); return(base) }
  entrada <- trimws(url)
  # Verify URL validity even on cache hits; reuse only known-good cached bytes.
  host_ok <- tryCatch(.host_imagen_publico(entrada), error = function(e) e)
  if (inherits(host_ok, "error")) { base$error <- conditionMessage(host_ok); return(base) }
  meta_path <- file.path(cache_dir, paste0(id, ".json"))
  if (file.exists(meta_path)) {
    meta <- tryCatch(jsonlite::read_json(meta_path, simplifyVector = TRUE),
                     error = function(e) NULL)
    if (is.list(meta) && is.character(meta$mime) && length(meta$mime) == 1L &&
        meta$mime %in% c("image/png","image/jpeg","image/webp") &&
        is.numeric(meta$width) && length(meta$width) == 1L &&
        is.numeric(meta$height) && length(meta$height) == 1L &&
        is.finite(meta$width) && is.finite(meta$height)) {
      extension <- switch(meta$mime, "image/png" = "png", "image/jpeg" = "jpg", "image/webp" = "webp")
      existente <- file.path(cache_dir, paste0(id, ".", extension))
      if (file.exists(existente) && !is.na(file.info(existente)$size) &&
          file.info(existente)$size <= max_bytes &&
          identical(.tipo_imagen_firma(existente), meta$mime)) {
        base$mime <- meta$mime; base$local_path <- existente
        base$width <- as.integer(meta$width); base$height <- as.integer(meta$height)
        base$status <- "ok"; base$error <- NULL
        return(base)
      }
    }
  }
  temporal <- tempfile("download_", tmpdir = cache_dir)
  on.exit(unlink(temporal), add = TRUE)
  resultado <- tryCatch({
    actual <- entrada
    for (redir in 0:max_redirects) {
      host <- .host_imagen_publico(actual)
      ip <- dns(host)
      if (!.ipv4_publica(ip)) stop("The image host resolves to a blocked network.", call. = FALSE)
      respuesta <- fetcher(actual, temporal, host, ip, max_bytes, timeout)
      if (!is.list(respuesta) || is.null(respuesta$status_code))
        stop("Invalid image server response.", call. = FALSE)
      status <- as.integer(respuesta$status_code)
      if (status %in% c(301L,302L,303L,307L,308L)) {
        if (redir >= max_redirects)
          stop("Too many image URL redirects.", call. = FALSE)
        location <- respuesta$location
        if (is.null(location) || !is.character(location) ||
            length(location) != 1L || !nzchar(location))
          stop("The image redirect has no valid destination.", call. = FALSE)
        actual <- xml2::url_absolute(location, actual)
        .host_imagen_publico(actual)
        next
      }
      if (status != 200L)
        stop(sprintf("Image server returned HTTP %d.", status), call. = FALSE)
      if (!file.exists(temporal) || file.info(temporal)$size == 0 ||
          file.info(temporal)$size > max_bytes)
        stop("The downloaded image is empty or exceeds the size limit.", call. = FALSE)
      response_type <- respuesta$type %||% ""
      mime <- if (length(response_type) == 1L && !is.na(response_type) &&
                  nzchar(response_type))
        tolower(trimws(strsplit(response_type, ";", fixed = TRUE)[[1L]][1L]))
      else ""
      if (!mime %in% c("image/png", "image/jpeg", "image/webp"))
        stop("The image URL did not return a supported image MIME type.", call. = FALSE)
      firma <- .tipo_imagen_firma(temporal)
      if (!identical(mime, firma))
        stop("The downloaded image bytes do not match the MIME type.", call. = FALSE)
      dimensiones <- .dimensionar_imagen(temporal, mime)
      # After checking declared dimensions, decode once to reject damaged
      # or truncated files and prevent subsequent Word/image engines from
      # receiving a file whose header merely mimics an image.
      lectura <- tryCatch(magick::image_read(temporal), error = function(e) NULL)
      if (is.null(lectura))
        stop("The downloaded image could not be decoded.", call. = FALSE)
      real <- magick::image_info(lectura)
      if (nrow(real) != 1L ||
          !identical(as.integer(real$width[[1L]]), dimensiones[["width"]]) ||
          !identical(as.integer(real$height[[1L]]), dimensiones[["height"]]))
        stop("The downloaded image dimensions are inconsistent.", call. = FALSE)
      rm(lectura)
      extension <- switch(mime, "image/png" = "png", "image/jpeg" = "jpg", "image/webp" = "webp")
      destino <- file.path(cache_dir, paste0(id, ".", extension))
      if (!file.copy(temporal, destino, overwrite = TRUE))
        stop("Could not store the validated image.", call. = FALSE)
      jsonlite::write_json(list(mime = mime, width = unname(dimensiones[["width"]]),
                                height = unname(dimensiones[["height"]])),
                           meta_path, auto_unbox = TRUE)
      base$mime <- mime; base$local_path <- destino
      base$width <- unname(dimensiones[["width"]])
      base$height <- unname(dimensiones[["height"]])
      base$status <- "ok"; base$error <- NULL
      return(base)
    }
  }, error = function(e) e)
  if (inherits(resultado, "error")) {
    # Do not return a URL (including signed query strings) in an error message.
    base$error <- conditionMessage(resultado)
    return(base)
  }
  resultado
}

#' Resolve a remote image into a validated local resource
#'
#' Downloads **only when called**. Supports public HTTPS image URLs with
#' PNG/JPEG/WebP bytes and matching MIME types. DNS addresses are checked and
#' pinned for every request; redirects are validated individually. HTTP, local
#' addresses, nonstandard ports and view-only Google Drive links are unsupported.
#' The source URL is not stored in the returned resource.
#'
#' @param url A single URL or an empty value.
#' @param cache_dir Directory from `crear_cache_imagenes()`; if `NULL`, a new
#'   private cache is created, available through the `cache_dir` result field.
#' @param max_bytes Maximum downloaded bytes (default 10 MiB; hard cap 50 MiB).
#' @param timeout Timeout in seconds per HTTPS request (1 to 120).
#' @param max_redirects Maximum checked HTTPS redirects (0 to 5).
#' @return List with `source`, `resource_id`, `mime`, `local_path`, `width`,
#'   `height`, `status` (`ok`, `missing`, or `error`), `error`, and `cache_dir`;
#'   reserved fields `sheet`, `cell`, `row`, and `column` are `NULL` for URLs.
#' @export
resolver_imagen_url <- function(url, cache_dir = NULL,
                                max_bytes = 10485760, timeout = 15,
                                max_redirects = 3L) {
  if (is.null(cache_dir)) cache_dir <- crear_cache_imagenes()
  .resolver_imagen_url_impl(url, cache_dir, max_bytes, timeout, max_redirects,
                           dns = .dns_imagen_publica,
                           fetcher = .descarga_imagen_https)
}
