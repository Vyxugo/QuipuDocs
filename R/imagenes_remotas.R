# The heuristic is deliberately distinct from validating the downloaded bytes.
.tipo_url_imagen <- function(x) {
  x <- as.character(x)
  if (length(x) != 1L || is.na(x) || !nzchar(trimws(x))) return("empty")
  x <- trimws(x)
  if (!grepl("^https?://[^[:space:]]+$", x, ignore.case = TRUE)) return("text")
  if (grepl("\\.(png|jpe?g|webp)([?#].*)?$", x, ignore.case = TRUE) ||
      !is.null(.id_imagen_drive(x))) "image_url" else "web_url"
}

# Phase 6 / Entrega 8 corrective patch: support public Google Drive *file* links.
# Extract only file IDs from well-defined link formats; never follow arbitrary
# user-supplied endpoints, redirect targets or query-provided download URLs.
# This is a syntactic helper: it does not make requests or infer permissions.
.id_imagen_drive <- function(url) {
  if (!is.character(url) || length(url) != 1L || is.na(url) ||
      nchar(url, type = "bytes") > 4096L) return(NULL)
  url <- trimws(url)
  coincidencia <- regexec(
    "^https://(?:drive\\.google\\.com|www\\.drive\\.google\\.com)(/[^#]*)(?:#.*)?$",
    url, ignore.case = TRUE, perl = TRUE)
  partes <- regmatches(url, coincidencia)[[1L]]
  if (length(partes) < 2L) return(NULL)
  ruta <- partes[[2L]]
  archivo <- regmatches(ruta, regexec(
    "^/file/d/([A-Za-z0-9_-]{10,200})(?:/(?:view|preview|edit|download))?(?:\\?.*)?$",
    ruta, ignore.case = TRUE, perl = TRUE))[[1L]]
  if (length(archivo) == 2L) return(archivo[[2L]])
  if (!grepl("^/(?:uc|open)\\?", ruta, ignore.case = TRUE, perl = TRUE))
    return(NULL)
  coincidencias <- regmatches(ruta, gregexpr(
    "(?:[?&])id=([A-Za-z0-9_-]{10,200})(?:&|$)", ruta, perl = TRUE))[[1L]]
  if (length(coincidencias) != 1L) return(NULL)
  id <- sub("^[?&]id=", "", coincidencias[[1L]])
  sub("&$", "", id)
}

# Some public Drive links require a resource key in addition to their ID.
# Copy only a single, strictly bounded token; do not propagate other query
# parameters (which might be tracking URLs or crafted redirect destinations).
.clave_recurso_drive <- function(url) {
  pares <- regmatches(url, gregexpr(
    "(?:[?&])resourcekey=([A-Za-z0-9_-]{1,200})(?:&|#|$)",
    url, perl = TRUE))[[1L]]
  if (length(pares) != 1L) return(NULL)
  clave <- sub("^[?&]resourcekey=", "", pares[[1L]])
  sub("[&#]$", "", clave)
}

# Use canonical, bounded HTTPS endpoints; public downloads may redirect to a
# checked googleusercontent host. The second endpoint covers Drive instances
# returning a HTML preview or sign-in page from the first one.
.urls_descarga_drive <- function(id, resource_key = NULL) {
  stopifnot(is.character(id), length(id) == 1L,
            grepl("^[A-Za-z0-9_-]{10,200}$", id))
  if (!is.null(resource_key)) stopifnot(is.character(resource_key),
    length(resource_key) == 1L, grepl("^[A-Za-z0-9_-]{1,200}$", resource_key))
  suffix <- if (is.null(resource_key)) "" else paste0("&resourcekey=", resource_key)
  c(paste0("https://drive.google.com/uc?export=download&id=", id, suffix),
    paste0("https://drive.usercontent.google.com/download?id=", id,
           "&export=download&confirm=t", suffix))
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
    useragent = "quipu/0.3 (image-resource-reader)"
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
  drive_id <- .id_imagen_drive(entrada)
  candidatas <- if (is.null(drive_id)) entrada else
    .urls_descarga_drive(drive_id, .clave_recurso_drive(entrada))
  ultimo_error <- NULL
  for (candidata in candidatas) {
    resultado <- tryCatch({
    actual <- candidata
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
      firma <- .tipo_imagen_firma(temporal)
      tipos_imagen <- c("image/png", "image/jpeg", "image/webp")
      # Some public Drive downloads are served as generic binary attachments.
      # Accept those ONLY for canonical Drive file links, and ONLY after the
      # exact PNG/JPEG/WebP signature and full decode have been verified.
      if (!is.null(drive_id) &&
          mime %in% c("application/octet-stream", "binary/octet-stream",
                      "application/x-download", "application/force-download") &&
          !is.na(firma) && firma %in% tipos_imagen) mime <- firma
      if (!mime %in% tipos_imagen)
        stop("The image URL did not return a supported image MIME type.", call. = FALSE)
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
    if (inherits(resultado, "error")) ultimo_error <- resultado
  }
  # Do not return the original URL, its file identifier, or signed credentials
  # to the UI or batch log. A private/restricted Drive file requires explicit
  # sharing permission; a Google Sheets session alone is not Drive access.
  if (!is.null(drive_id)) {
    base$error <- paste0(
      "Google Drive image unavailable. Share the file with 'Anyone with the link' ",
      "(Viewer), or use a direct public HTTPS PNG/JPEG/WebP image URL. ",
      "Download detail: ", conditionMessage(ultimo_error))
  } else {
    base$error <- conditionMessage(ultimo_error)
  }
  base
}

#' Resolve a remote image into a validated local resource
#'
#' Downloads **only when called**. Supports public HTTPS image URLs with
#' PNG/JPEG/WebP bytes and matching MIME types. DNS addresses are checked and
#' pinned for every request; redirects are validated individually. HTTP, local
#' addresses and nonstandard ports are unsupported. Public Google Drive
#' file links are resolved to download endpoints; private files require public
#' Viewer access or a separately available direct image URL.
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
