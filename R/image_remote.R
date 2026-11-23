# Classify text without downloading or validating remote image bytes.
.classify_image_url <- function(x) {
  x <- as.character(x)
  if (length(x) != 1L || is.na(x) || !nzchar(trimws(x))) {
    return("empty")
  }

  x <- trimws(x)
  if (!grepl("^https?://[^[:space:]]+$", x, ignore.case = TRUE)) {
    return("text")
  }
  if (grepl("\\.(png|jpe?g|webp)([?#].*)?$", x, ignore.case = TRUE) ||
      !is.null(.extract_drive_image_id(x))) {
    return("image_url")
  }
  "web_url"
}

# Accept only recognized public Google Drive file-link formats.
.extract_drive_image_id <- function(url) {
  if (!is.character(url) || length(url) != 1L || is.na(url) ||
      nchar(url, type = "bytes") > 4096L) {
    return(NULL)
  }

  match <- regmatches(trimws(url), regexec(
    "^https://(?:drive\\.google\\.com|www\\.drive\\.google\\.com)(/[^#]*)(?:#.*)?$",
    trimws(url), ignore.case = TRUE, perl = TRUE
  ))[[1L]]
  if (length(match) != 2L) {
    return(NULL)
  }

  path <- match[[2L]]
  file_match <- regmatches(path, regexec(
    "^/file/d/([A-Za-z0-9_-]{10,200})(?:/(?:view|preview|edit|download))?(?:\\?.*)?$",
    path, ignore.case = TRUE, perl = TRUE
  ))[[1L]]
  if (length(file_match) == 2L) {
    return(file_match[[2L]])
  }
  if (!grepl("^/(?:uc|open)\\?", path, ignore.case = TRUE, perl = TRUE)) {
    return(NULL)
  }

  ids <- regmatches(path, gregexpr(
    "(?:[?&])id=([A-Za-z0-9_-]{10,200})(?:&|$)", path, perl = TRUE
  ))[[1L]]
  if (length(ids) != 1L) {
    return(NULL)
  }
  sub("&$", "", sub("^[?&]id=", "", ids[[1L]]))
}

# Only copy a bounded resource key from the query, never arbitrary parameters.
.drive_resource_key <- function(url) {
  if (!is.character(url) || length(url) != 1L || is.na(url) ||
      nchar(url, type = "bytes") > 4096L) {
    return(NULL)
  }
  query_url <- strsplit(url, "#", fixed = TRUE)[[1L]][[1L]]
  matches <- regmatches(query_url, gregexpr(
    "(?:[?&])resourcekey=([A-Za-z0-9_-]{1,200})(?:&|$)",
    query_url, perl = TRUE
  ))[[1L]]
  if (length(matches) != 1L) {
    return(NULL)
  }
  sub("&$", "", sub("^[?&]resourcekey=", "", matches[[1L]]))
}

# Use fixed Google download endpoints instead of user-provided endpoints.
.drive_download_urls <- function(id, resource_key = NULL) {
  if (!is.character(id) || length(id) != 1L || is.na(id) ||
      !grepl("^[A-Za-z0-9_-]{10,200}$", id)) {
    abort_quipu("errors.invalid_drive_image_link")
  }
  if (!is.null(resource_key) &&
      (!is.character(resource_key) || length(resource_key) != 1L ||
       is.na(resource_key) ||
       !grepl("^[A-Za-z0-9_-]{1,200}$", resource_key))) {
    abort_quipu("errors.invalid_drive_image_link")
  }

  suffix <- if (is.null(resource_key)) "" else {
    paste0("&resourcekey=", resource_key)
  }
  c(
    paste0("https://drive.google.com/uc?export=download&id=", id, suffix),
    paste0(
      "https://drive.usercontent.google.com/download?id=", id,
      "&export=download&confirm=t", suffix
    )
  )
}

# Return the validated DNS host; URL strings are never passed to DNS directly.
.is_public_image_host <- function(url) {
  if (!is.character(url) || length(url) != 1L || is.na(url) ||
      nchar(url, type = "bytes") > 4096L ||
      !grepl("^https://", url, ignore.case = TRUE)) {
    abort_quipu("errors.image_https_only")
  }

  authority <- sub("^https://", "", url, ignore.case = TRUE)
  authority <- sub("[/?#].*$", "", authority, perl = TRUE)
  if (!nzchar(authority)) {
    abort_quipu("errors.image_host_unsupported")
  }
  if (grepl(":443$", authority)) {
    authority <- sub(":443$", "", authority)
  }
  if (!grepl("^[A-Za-z0-9.-]+$", authority) ||
      grepl(
        "(^\\.|\\.$|\\.\\.|^localhost$|\\.(local|localhost|internal|test|invalid)$)",
        authority, ignore.case = TRUE
      )) {
    abort_quipu("errors.image_host_unsupported")
  }

  labels <- strsplit(authority, ".", fixed = TRUE)[[1L]]
  if (length(labels) < 2L || any(nchar(labels) > 63L) ||
      any(!grepl("^[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?$", labels)) ||
      !grepl("[A-Za-z]", utils::tail(labels, 1L))) {
    abort_quipu("errors.image_public_hostname_required")
  }
  tolower(authority)
}

# Reject private, reserved, link-local, multicast and documentation IPv4 ranges.
.is_public_ipv4 <- function(ip) {
  if (!is.character(ip) || length(ip) != 1L || is.na(ip) ||
      !grepl("^[0-9]{1,3}(\\.[0-9]{1,3}){3}$", ip)) {
    return(FALSE)
  }

  octets <- as.integer(strsplit(ip, ".", fixed = TRUE)[[1L]])
  if (anyNA(octets) || any(octets > 255L)) {
    return(FALSE)
  }
  a <- octets[[1L]]
  b <- octets[[2L]]
  c <- octets[[3L]]

  if (a %in% c(0L, 10L, 127L) || a >= 224L ||
      (a == 100L && b >= 64L && b <= 127L) ||
      (a == 169L && b == 254L) ||
      (a == 172L && b >= 16L && b <= 31L) ||
      (a == 192L && ((b == 0L && c %in% c(0L, 2L)) ||
                     (b == 88L && c == 99L) || b == 168L)) ||
      (a == 198L && (b %in% c(18L, 19L) ||
                     (b == 51L && c == 100L))) ||
      (a == 203L && b == 0L && c == 113L)) {
    return(FALSE)
  }
  TRUE
}

# Reject the host when any resolved IPv4 address is not public.
.resolve_public_image_dns <- function(host) {
  ips <- tryCatch(
    as.character(curl::nslookup(host, ipv4_only = TRUE, multiple = TRUE)),
    error = function(error) character()
  )
  if (!length(ips) || !all(vapply(ips, .is_public_ipv4, logical(1)))) {
    abort_quipu("errors.image_dns_blocked")
  }
  ips[[1L]]
}

# Pin DNS for HTTPS, disable proxies and follow no redirects implicitly.
.download_https_image <- function(url, file_path, host, ip,
                                  max_bytes, timeout) {
  handle <- curl::new_handle(
    followlocation = FALSE,
    connecttimeout = min(5, timeout),
    timeout = timeout,
    maxredirs = 0L,
    proxy = "",
    noproxy = "*",
    ssl_verifypeer = TRUE,
    ssl_verifyhost = 2L,
    resolve = paste0(host, ":443:", ip),
    useragent = "quipu/0.3 (image-resource-reader)"
  )

  connection <- file(file_path, open = "wb")
  on.exit(close(connection), add = TRUE)
  downloaded <- 0
  exceeded <- FALSE
  response <- tryCatch(
    curl::curl_fetch_stream(url, function(bytes) {
      downloaded <<- downloaded + length(bytes)
      if (downloaded > max_bytes) {
        exceeded <<- TRUE
        abort_quipu("errors.image_download_size_exceeded")
      }
      writeBin(bytes, connection)
    }, handle = handle),
    error = function(error) {
      if (exceeded) {
        abort_quipu("errors.image_download_size_exceeded")
      }
      abort_quipu("errors.image_url_inaccessible")
    }
  )

  headers <- curl::parse_headers(response$headers)
  location <- grep("^location:", headers, value = TRUE, ignore.case = TRUE)
  if (length(location)) {
    location <- trimws(sub("^[^:]+:", "", utils::tail(location, 1L)))
  } else {
    location <- NULL
  }
  list(
    status_code = response$status_code,
    type = response$type,
    location = location
  )
}

# Hash the URL without storing credentials or the original URL in the cache.
.url_resource_id <- function(url) {
  temp_path <- tempfile("quipu_url_id_")
  on.exit(unlink(temp_path), add = TRUE)
  writeBin(charToRaw(enc2utf8(url)), temp_path)
  unname(tools::md5sum(temp_path))
}

.base_image_resource <- function(id, cache, status = "error", error = NULL) {
  list(
    source = "url", sheet = NULL, cell = NULL, row = NULL, column = NULL,
    resource_id = id, mime = NULL, local_path = NULL,
    width = NULL, height = NULL, status = status, error = error,
    cache_dir = cache, error_key = NULL, error_parameters = list(),
    error_context = NULL
  )
}

# A resource error keeps its language-neutral key for later Shiny rendering.
.format_image_resource_error <- function(resource, language = "en") {
  detail <- do.call(
    translate_quipu,
    c(list(key = resource$error_key, language = language),
      resource$error_parameters)
  )
  if (identical(resource$error_context, "drive")) {
    return(translate_quipu(
      "errors.drive_image_unavailable", language = language, detail
    ))
  }
  detail
}

.image_resource_failure <- function(resource, key, language,
                                    parameters = list(), status = "error",
                                    drive = FALSE) {
  resource$status <- status
  resource$error_key <- key
  resource$error_parameters <- parameters
  resource$error_context <- if (drive) "drive" else NULL
  resource$error <- .format_image_resource_error(resource, language)
  resource
}

.image_failure_from_condition <- function(resource, condition, language,
                                          drive = FALSE) {
  if (inherits(condition, "quipu_condition") &&
      is.character(condition$key) && length(condition$key) == 1L) {
    return(.image_resource_failure(
      resource, condition$key, language,
      parameters = condition$parameters, drive = drive
    ))
  }
  .image_resource_failure(
    resource, "errors.image_url_inaccessible", language, drive = drive
  )
}

.validate_image_download_limits <- function(max_bytes, timeout,
                                            max_redirects) {
  if (!is.numeric(max_bytes) || length(max_bytes) != 1L ||
      !is.finite(max_bytes) || max_bytes < 1024 ||
      max_bytes > 52428800 ||
      !is.numeric(timeout) || length(timeout) != 1L ||
      !is.finite(timeout) || timeout < 1 || timeout > 120 ||
      !is.numeric(max_redirects) || length(max_redirects) != 1L ||
      !is.finite(max_redirects) || max_redirects < 0 ||
      max_redirects > 5 || max_redirects != floor(max_redirects)) {
    abort_quipu("errors.image_download_limits_invalid")
  }
  invisible(TRUE)
}

# Reject symbolic links before reading from or writing into a private cache.
.is_image_cache_symlink <- function(path) {
  target <- tryCatch(Sys.readlink(path), error = function(error) NA_character_)
  length(target) == 1L && !is.na(target) && nzchar(target)
}

# Require matching MIME, bounded dimensions and successful full image decode.
.verify_image_file <- function(path, mime, max_bytes) {
  info <- file.info(path)
  if (!file.exists(path) || nrow(info) != 1L ||
      is.na(info$size) || info$size < 1 || info$size > max_bytes ||
      .is_image_cache_symlink(path)) {
    abort_quipu("errors.image_download_empty_or_large")
  }
  if (!identical(.image_signature_type(path), mime)) {
    abort_quipu("errors.image_mime_mismatch")
  }

  dimensions <- .detect_image_dimensions(path, mime)
  decoded <- tryCatch(magick::image_read(path), error = function(error) NULL)
  if (is.null(decoded)) {
    abort_quipu("errors.image_decode_failed")
  }
  actual <- tryCatch(magick::image_info(decoded), error = function(error) NULL)
  if (is.null(actual) || nrow(actual) != 1L ||
      !identical(as.integer(actual$width[[1L]]), dimensions[["width"]]) ||
      !identical(as.integer(actual$height[[1L]]), dimensions[["height"]])) {
    abort_quipu("errors.image_dimensions_mismatch")
  }
  dimensions
}

# Treat cached metadata as untrusted and validate cached bytes again.
.read_cached_image <- function(cache_dir, id, max_bytes) {
  meta_path <- file.path(cache_dir, paste0(id, ".json"))
  meta_info <- file.info(meta_path)
  if (!file.exists(meta_path) || .is_image_cache_symlink(meta_path) ||
      nrow(meta_info) != 1L || is.na(meta_info$size) ||
      meta_info$size > 2048L) {
    return(NULL)
  }
  meta <- tryCatch(
    jsonlite::read_json(meta_path, simplifyVector = TRUE),
    error = function(error) NULL
  )
  if (!is.list(meta) || !is.character(meta$mime) ||
      length(meta$mime) != 1L ||
      !(meta$mime %in% c("image/png", "image/jpeg", "image/webp")) ||
      !is.numeric(meta$width) || length(meta$width) != 1L ||
      !is.numeric(meta$height) || length(meta$height) != 1L ||
      !is.finite(meta$width) || !is.finite(meta$height) ||
      meta$width < 1 || meta$height < 1 ||
      meta$width > 15000 || meta$height > 15000 ||
      meta$width != floor(meta$width) ||
      meta$height != floor(meta$height)) {
    return(NULL)
  }

  extension <- switch(meta$mime,
    "image/png" = "png", "image/jpeg" = "jpg", "image/webp" = "webp"
  )
  path <- file.path(cache_dir, paste0(id, ".", extension))
  dimensions <- tryCatch(
    .verify_image_file(path, meta$mime, max_bytes),
    error = function(error) NULL
  )
  if (is.null(dimensions) ||
      !identical(as.integer(meta$width), dimensions[["width"]]) ||
      !identical(as.integer(meta$height), dimensions[["height"]])) {
    return(NULL)
  }
  list(path = path, mime = meta$mime, dimensions = dimensions)
}

# Publish a verified image and its minimal metadata inside the private cache.
.store_cached_image <- function(source, cache_dir, id, mime, dimensions) {
  extension <- switch(mime,
    "image/png" = "png", "image/jpeg" = "jpg", "image/webp" = "webp"
  )
  destination <- file.path(cache_dir, paste0(id, ".", extension))
  meta_path <- file.path(cache_dir, paste0(id, ".json"))
  if (.is_image_cache_symlink(destination) ||
      .is_image_cache_symlink(meta_path)) {
    abort_quipu("errors.image_cache_store_failed")
  }

  copied <- tryCatch(
    isTRUE(file.copy(source, destination, overwrite = TRUE)),
    error = function(error) FALSE,
    warning = function(warning) FALSE
  )
  if (!copied) {
    abort_quipu("errors.image_cache_store_failed")
  }

  written <- tryCatch({
    jsonlite::write_json(
      list(
        mime = mime,
        width = unname(dimensions[["width"]]),
        height = unname(dimensions[["height"]])
      ),
      meta_path,
      auto_unbox = TRUE
    )
    TRUE
  }, error = function(error) FALSE, warning = function(warning) FALSE)
  if (!written) {
    unlink(c(destination, meta_path))
    abort_quipu("errors.image_cache_store_failed")
  }
  destination
}

# Inject DNS and transport functions for offline tests; perform no implicit I/O.
.resolve_image_url_impl <- function(url, cache_dir, max_bytes, timeout,
                                    max_redirects, dns, fetcher,
                                    language = "en") {
  language <- .validate_quipu_language(language)
  id <- if (is.character(url) && length(url) == 1L && !is.na(url)) {
    .url_resource_id(url)
  } else {
    "missing"
  }
  resource <- .base_image_resource(id, cache_dir)
  if (!is.character(url) || length(url) != 1L || is.na(url) ||
      !nzchar(trimws(url))) {
    return(.image_resource_failure(
      resource, "errors.image_url_missing", language, status = "missing"
    ))
  }

  input_url <- trimws(url)
  check <- tryCatch({
    .validate_image_cache(cache_dir)
    .validate_image_download_limits(max_bytes, timeout, max_redirects)
    .is_public_image_host(input_url)
    TRUE
  }, error = function(error) error)
  if (inherits(check, "error")) {
    return(.image_failure_from_condition(resource, check, language))
  }

  cached <- .read_cached_image(cache_dir, id, max_bytes)
  if (!is.null(cached)) {
    resource$mime <- cached$mime
    resource$local_path <- cached$path
    resource$width <- unname(cached$dimensions[["width"]])
    resource$height <- unname(cached$dimensions[["height"]])
    resource$status <- "ok"
    return(resource)
  }

  drive_id <- .extract_drive_image_id(input_url)
  urls <- if (is.null(drive_id)) {
    input_url
  } else {
    .drive_download_urls(drive_id, .drive_resource_key(input_url))
  }
  temp_path <- tempfile("quipu_download_", tmpdir = cache_dir)
  on.exit(unlink(temp_path), add = TRUE)
  last_error <- NULL

  for (candidate in urls) {
    attempt <- tryCatch({
      current_url <- candidate
      for (redirect_index in 0:as.integer(max_redirects)) {
        host <- .is_public_image_host(current_url)
        ip <- dns(host)
        if (!.is_public_ipv4(ip)) {
          abort_quipu("errors.image_dns_blocked")
        }

        # A redirect or previous Drive endpoint must not leave stale bytes.
        if (file.exists(temp_path)) {
          unlink(temp_path)
        }
        response <- fetcher(
          current_url, temp_path, host, ip, max_bytes, timeout
        )
        if (!is.list(response) ||
            !is.numeric(response$status_code) ||
            length(response$status_code) != 1L ||
            !is.finite(response$status_code) ||
            response$status_code != floor(response$status_code) ||
            response$status_code < 100 || response$status_code > 599) {
          abort_quipu("errors.image_http_response_invalid")
        }
        status <- as.integer(response$status_code)
        if (status %in% c(301L, 302L, 303L, 307L, 308L)) {
          if (redirect_index >= max_redirects) {
            abort_quipu("errors.image_redirect_limit")
          }
          location <- response$location
          if (!is.character(location) || length(location) != 1L ||
              is.na(location) || !nzchar(trimws(location))) {
            abort_quipu("errors.image_redirect_missing")
          }
          current_url <- xml2::url_absolute(location, current_url)
          .is_public_image_host(current_url)
          next
        }
        if (status != 200L) {
          abort_quipu("errors.image_http_status", status)
        }

        response_type <- response$type
        if (!is.character(response_type) ||
            length(response_type) != 1L || is.na(response_type)) {
          response_type <- ""
        }
        mime <- tolower(trimws(sub(";.*$", "", response_type)))
        if (!file.exists(temp_path)) {
          abort_quipu("errors.image_download_empty_or_large")
        }
        signature <- .image_signature_type(temp_path)
        supported <- c("image/png", "image/jpeg", "image/webp")
        if (!is.null(drive_id) &&
            mime %in% c(
              "application/octet-stream", "binary/octet-stream",
              "application/x-download", "application/force-download"
            ) && !is.na(signature) && signature %in% supported) {
          mime <- signature
        }
        if (!(mime %in% supported)) {
          abort_quipu("errors.image_mime_unsupported")
        }

        dimensions <- .verify_image_file(temp_path, mime, max_bytes)
        destination <- .store_cached_image(
          temp_path, cache_dir, id, mime, dimensions
        )
        resource$mime <- mime
        resource$local_path <- destination
        resource$width <- unname(dimensions[["width"]])
        resource$height <- unname(dimensions[["height"]])
        resource$status <- "ok"
        return(resource)
      }
    }, error = function(error) error)
    if (inherits(attempt, "error")) {
      last_error <- attempt
    }
  }

  .image_failure_from_condition(
    resource, last_error, language, drive = !is.null(drive_id)
  )
}

#' Resolve a public HTTPS image into a validated local resource
#'
#' Downloads only when called. Supports public PNG, JPEG and WebP URLs, plus
#' public Google Drive file links. Every redirect is checked independently;
#' DNS is validated and pinned to the HTTPS request. Local hosts, private
#' addresses, HTTP URLs and nonstandard ports are rejected. The source URL
#' is not returned or saved in metadata.
#'
#' @param url A single URL or an empty value.
#' @param cache_dir Directory from [create_image_cache()]. If `NULL`, a new
#'   private image cache is created and returned in `cache_dir`.
#' @param max_bytes Maximum download size (default 10 MiB, hard cap 50 MiB).
#' @param timeout Per-request timeout in seconds, from 1 to 120.
#' @param max_redirects Maximum number of checked redirects, from 0 to 5.
#' @param language User-facing error language: `"en"` (default) or `"es"`.
#' @return A resource list containing `source`, `resource_id`, `mime`,
#'   `local_path`, `width`, `height`, `status`, `error`, and `cache_dir`.
#'   On failure, `error_key`, `error_parameters`, and `error_context` allow the
#'   application to retranslate the error for another session language.
#' @export
resolve_image_url <- function(url, cache_dir = NULL,
                              max_bytes = 10485760, timeout = 15,
                              max_redirects = 3L, language = "en") {
  language <- .validate_quipu_language(language)
  if (is.null(cache_dir)) {
    cache_dir <- create_image_cache()
  }
  .resolve_image_url_impl(
    url, cache_dir, max_bytes, timeout, max_redirects,
    dns = .resolve_public_image_dns,
    fetcher = .download_https_image,
    language = language
  )
}
