# Determine the supported template family before creating output files.
.detect_template_type <- function(template) {
  if (!is.character(template) || length(template) != 1L ||
      is.na(template) || !nzchar(trimws(template))) {
    abort_quipu("errors.batch_invalid_template")
  }
  extension <- tolower(tools::file_ext(template))
  if (identical(extension, "docx")) return("word")
  if (extension %in% c("png", "jpg", "jpeg")) return("image")
  abort_quipu("errors.batch_unsupported_template")
}

.batch_empty_errors <- function() {
  errors <- data.frame(
    row = integer(), batch_row = integer(),
    message = character(), error_key = character(),
    stringsAsFactors = FALSE
  )
  errors$error_parameters <- I(vector("list", 0L))
  errors
}

.batch_add_error <- function(errors, row, key, parameters = list(),
                             language = "en", batch_row = NA_integer_) {
  message <- do.call(
    translate_quipu,
    c(list(key = key, language = language), parameters)
  )
  record <- data.frame(
    row = as.integer(row), batch_row = as.integer(batch_row),
    message = message, error_key = key,
    stringsAsFactors = FALSE
  )
  record$error_parameters <- I(list(parameters))
  rbind(errors, record)
}

.batch_add_condition_error <- function(errors, row, condition,
                                       language = "en",
                                       batch_row = NA_integer_) {
  if (inherits(condition, "quipu_condition")) {
    return(.batch_add_error(
      errors, row, condition$key, condition$parameters, language,
      batch_row = batch_row
    ))
  }
  .batch_add_error(errors, row, "errors.batch_generation_failed",
                   language = language, batch_row = batch_row)
}

# Preserve exact Excel cell-to-row associations for unmapped image fields.
.batch_attach_image_refs <- function(data, elements) {
  if (!is.null(attr(data, "quipu_image_refs"))) return(data)
  images <- attr(data, "quipu_embedded_images")
  required <- c("column", "status", "data_row")
  if (!is.data.frame(images) || !nrow(images) ||
      !all(required %in% names(images))) return(data)

  elements <- Filter(function(element) identical(element$type, "image"),
                     elements)
  fields <- unique(unlist(lapply(elements, function(element) {
    source <- trimws(element$text)
    found <- extract_text_fields(source)
    if (length(found) == 1L &&
        identical(source, paste0("{{", found[[1L]], "}}"))) found else character()
  }), use.names = FALSE))
  normalized <- normalize_field_name(names(data))
  refs <- lapply(fields, function(field) {
    column <- match(field, normalized)
    if (is.na(column)) return(NULL)
    selected <- images[
      !is.na(images$column) & images$column == column &
        !is.na(images$status) & images$status == "available" &
        !is.na(images$data_row) & images$data_row >= 1L &
        images$data_row <= nrow(data), , drop = FALSE
    ]
    if (!nrow(selected)) return(NULL)
    selected$field <- field
    selected
  })
  refs <- Filter(Negate(is.null), refs)
  if (length(refs)) attr(data, "quipu_image_refs") <- do.call(rbind, refs)
  data
}

# Read row values without losing their embedded-image references.
get_row_values <- function(data, row, row_index, language) {
  values <- row_values(data, row, language = language)
  values$n <- as.character(row_index)
  values
}

# Check remote image values once per URL and report failures per source row.
.prevalidate_batch_image_urls <- function(data, template_type, fields,
                                          render_as, elements, cache_dir,
                                          row_indices = seq_len(nrow(data)),
                                          language = "en") {
  errors <- .batch_empty_errors()
  if (is.null(cache_dir) || !nrow(data)) return(errors)

  word_fields <- if (identical(template_type, "word")) {
    types <- .resolve_field_render_types(fields, render_as)
    names(types)[types == "image"]
  } else character()
  image_elements <- if (identical(template_type, "image")) {
    Filter(function(element) identical(element$type, "image"), elements)
  } else list()
  seen <- new.env(parent = emptyenv(), hash = TRUE)

  for (row in seq_len(nrow(data))) {
    values <- get_row_values(data, row, row_indices[[row]], language)
    candidates <- list()
    for (field in word_fields) candidates[[field]] <- values[[field]]

    for (element in image_elements) {
      source <- trimws(element$text)
      matches <- extract_text_fields(source)
      if (length(matches) == 1L &&
          identical(source, paste0("{{", matches[[1L]], "}}"))) {
        candidates[[matches[[1L]]]] <- values[[matches[[1L]]]]
      } else if (grepl("^https?://", source, ignore.case = TRUE)) {
        candidates[[source]] <- source
      }
    }

    for (field in names(candidates)) {
      value <- candidates[[field]]
      if (!is.character(value) || length(value) != 1L || is.na(value) ||
          !grepl("^https?://", trimws(value), ignore.case = TRUE)) next
      url <- trimws(value)
      identity <- .url_resource_id(url)
      if (exists(identity, envir = seen, inherits = FALSE)) {
        resource <- get(identity, envir = seen, inherits = FALSE)
      } else {
        resource <- tryCatch(
          resolve_image_url(url, cache_dir = cache_dir,
                            max_bytes = 50 * 1024^2, language = language),
          error = function(error) NULL
        )
        assign(identity, resource, envir = seen)
      }
      if (is.null(resource) || !identical(resource$status, "ok")) {
        label <- if (grepl("^https?://", field, ignore.case = TRUE)) {
          translate_quipu("messages.batch_image_source", language)
        } else field
        errors <- .batch_add_error(
          errors, row_indices[[row]], "errors.batch_image_unavailable",
          list(label), language, batch_row = row
        )
        break
      }
    }
  }
  errors
}

.batch_validate_formats <- function(formats, template_type) {
  supported <- if (identical(template_type, "word")) {
    c("docx", "pdf")
  } else c("png", "jpg", "pdf")
  if (is.null(formats)) {
    return(if (identical(template_type, "word")) "docx" else supported)
  }
  if (!is.character(formats) || !length(formats) || anyNA(formats) ||
      any(!nzchar(formats)) || anyDuplicated(formats) ||
      any(!formats %in% supported)) {
    abort_quipu("errors.batch_invalid_formats",
                paste(supported, collapse = ", "))
  }
  formats
}

.batch_output_paths <- function(output_dir, formats) {
  folders <- c(docx = "Word", pdf = "PDF", png = "PNG", jpg = "JPEG")
  paths <- stats::setNames(
    file.path(output_dir, folders),
    names(folders)
  )
  for (format in formats) {
    directory <- paths[[format]]
    if (!dir.exists(directory) &&
        !dir.create(directory, recursive = TRUE, showWarnings = FALSE)) {
      abort_quipu("errors.batch_output_directory_failed")
    }
  }
  paths
}

.batch_default_filename <- function(data) {
  normalized <- normalize_field_name(names(data))
  for (field in c("filename", "file_name", "archivo", "nombre_archivo")) {
    if (field %in% normalized) return(paste0("{{", field, "}}"))
  }
  for (field in c("name", "nombre", "participant", "participante",
                  "recipient", "destinatario")) {
    if (field %in% normalized) return(paste0("{{n}}_{{", field, "}}"))
  }
  "{{n}}_document"
}

# Place a file inside an optional per-row subfolder, creating it on demand.
.batch_folder_path <- function(base, folder) {
  if (!nzchar(folder)) return(base)
  directory <- file.path(base, folder)
  if (!dir.exists(directory) &&
      !dir.create(directory, recursive = TRUE, showWarnings = FALSE)) {
    abort_quipu("errors.batch_output_directory_failed")
  }
  directory
}

# Resolve one subfolder name per row from a `{{field}}` pattern.
.batch_folder_names <- function(folder_pattern, data, row_indices, language) {
  if (is.null(folder_pattern)) return(rep("", nrow(data)))
  if (!is.character(folder_pattern) || length(folder_pattern) != 1L ||
      is.na(folder_pattern)) {
    abort_quipu("errors.batch_invalid_folder_pattern")
  }
  if (!nzchar(trimws(folder_pattern))) return(rep("", nrow(data)))
  fallback <- translate_quipu("messages.batch_no_folder_value", language = language)
  vapply(seq_len(nrow(data)), function(row) {
    values <- get_row_values(data, row, row_indices[[row]], language)
    folder <- trimws(fill_text_template(folder_pattern, values))
    folder <- gsub("^[_ .-]+|[_ .-]+$", "", folder)
    if (!nzchar(folder)) folder <- fallback
    sanitize_filename(folder, max_length = 60L)
  }, character(1))
}

#' Generate Word documents or certificates from table rows
#'
#' Each input row produces one set of requested output formats. Remote image
#' validation failures are reported per row without aborting the whole batch.
#' Uses the Quipu v3 certificate model and the renamed DOCX/PDF APIs.
#'
#' @param data A non-empty data frame, including optional `quipu_image_refs`.
#' @param template An existing DOCX, PNG, or JPEG template path.
#' @param output_dir Output directory, created if necessary. Defaults to a new
#'   folder inside [base::tempdir()]; pass a path to keep the generated files.
#' @param formats `"docx"`/`"pdf"` for Word or `"png"`/`"jpg"`/`"pdf"` for images.
#' @param filename_pattern Template for output names such as `"{{n}}_{{name}}"`.
#' @param folder_pattern Optional template that places each output in a
#'   subfolder, such as `"{{course}}"`. Rows with an empty value go to a
#'   shared fallback folder. `NULL` or `""` keeps every file in one folder.
#' @param elements Certificate elements using the Quipu v3 design structure.
#' @param progress Optional callback `function(current, total)`.
#' @param compress Create a ZIP containing successful outputs.
#' @param qr_size_cm QR side length for Word, in centimeters.
#' @param row_indices Original one-based data row numbers to use for `{{n}}`.
#' @param qr_background QR background: `"white"` or `"transparent"`.
#' @param qr_color QR module color.
#' @param qr_border QR border strategy: `"match"`, `"template"`, or `"none"`.
#' @param render_as Optional named field render types for DOCX templates.
#' @param image_fit Default Word image fitting strategy.
#' @param image_width_cm Default Word inline image width.
#' @param image_height_cm Optional maximum Word inline image height.
#' @param image_options Per-field Word image options.
#' @param image_cache_dir Optional Quipu private image cache.
#' @param allow_local_images Permit local image paths; servers should pass `FALSE`.
#' @param pdf_engine Either `"auto"` or `"dxpdf"`.
#' @param dpi Image certificate output DPI (72–1200).
#' @param language User-visible message/date language, `"en"` or `"es"`.
#' @return A list with `files`, `errors` (including localization keys),
#'   `warnings`, `warning_keys`, `directory`, and `zip`.
#' @export
#' @examples
#' template <- file.path(quipu_examples(), "invitation_letter.docx")
#' fields <- get_template_fields(template)
#' data <- as.data.frame(as.list(stats::setNames(fields, fields)))
#' result <- generate_batch(data, template,
#'                          output_dir = tempfile("quipu_output_"),
#'                          formats = "docx")
#' result$files
generate_batch <- function(data, template, output_dir = tempfile("quipu_output_"),
                           formats = NULL, filename_pattern = NULL,
                           folder_pattern = NULL, elements = NULL, progress = NULL,
                           compress = FALSE, qr_size_cm = 3,
                           row_indices = NULL, qr_background = "white",
                           qr_color = "#000000", qr_border = "match",
                           render_as = NULL, image_fit = "fit",
                           image_width_cm = 5, image_height_cm = NULL,
                           image_options = NULL, image_cache_dir = NULL,
                           allow_local_images = TRUE, pdf_engine = "auto",
                           dpi = 300, language = "en") {
  language <- .validate_quipu_language(language)
  template_type <- .detect_template_type(template)
  if (!file.exists(template) || dir.exists(template)) {
    abort_quipu("errors.batch_template_missing")
  }
  .validate_columns(data)
  if (!nrow(data)) abort_quipu("errors.batch_empty_data")
  formats <- .batch_validate_formats(formats, template_type)
  if (!is.character(output_dir) || length(output_dir) != 1L ||
      is.na(output_dir) || !nzchar(trimws(output_dir))) {
    abort_quipu("errors.batch_invalid_output_directory")
  }
  if (!is.logical(compress) || length(compress) != 1L || is.na(compress) ||
      !is.logical(allow_local_images) || length(allow_local_images) != 1L ||
      is.na(allow_local_images)) {
    abort_quipu("errors.batch_invalid_options")
  }
  if (!is.null(progress) && !is.function(progress)) {
    abort_quipu("errors.batch_invalid_progress")
  }
  if (is.null(row_indices)) row_indices <- seq_len(nrow(data))
  if (!is.numeric(row_indices) || length(row_indices) != nrow(data) ||
      anyNA(row_indices) || any(!is.finite(row_indices)) ||
      any(row_indices < 1 | row_indices != floor(row_indices)) ||
      any(row_indices > .Machine$integer.max)) {
    abort_quipu("errors.batch_invalid_row_indices")
  }
  row_indices <- as.integer(row_indices)
  if (!is.character(qr_background) || length(qr_background) != 1L ||
      is.na(qr_background) || !qr_background %in% c("white", "transparent") ||
      !is.character(qr_border) || length(qr_border) != 1L ||
      is.na(qr_border) || !qr_border %in% c("match", "template", "none")) {
    abort_quipu("errors.batch_invalid_qr_options")
  }
  if (!is.character(pdf_engine) || length(pdf_engine) != 1L ||
      is.na(pdf_engine) || !pdf_engine %in% c("auto", "dxpdf")) {
    abort_quipu("errors.pdf_invalid_engine")
  }
  if (identical(template_type, "image")) {
    if (is.null(elements) || !length(elements)) {
      abort_quipu("errors.batch_missing_design")
    }
    elements <- .normalize_design_elements(elements)
    dimensions <- .certificate_pixel_dimensions(template, dpi)
    data <- .batch_attach_image_refs(data, elements)
    fields <- unique(unlist(lapply(elements, function(element) {
      extract_text_fields(element$text)
    }), use.names = FALSE))
  } else {
    fields <- get_template_fields(template)
    dimensions <- NULL
  }
  fields <- normalize_field_name(fields)
  validation <- validate_data(data, fields)
  warnings <- character()
  warning_keys <- character()
  warning_parameters <- list()
  add_warning <- function(key, parameters = list()) {
    warnings <<- c(warnings, do.call(translate_quipu,
      c(list(key = key, language = language), parameters)))
    warning_keys <<- c(warning_keys, key)
    warning_parameters[[length(warning_parameters) + 1L]] <<- parameters
  }
  if (!validation$ok) {
    add_warning("warnings.batch_missing_fields",
                list(paste(validation$missing, collapse = ", ")))
  }
  if (identical(template_type, "word") && "pdf" %in% formats &&
      !nzchar(detect_pdf_engine(pdf_engine))) {
    abort_quipu("errors.pdf_engine_missing")
  }

  if (is.null(filename_pattern)) filename_pattern <- .batch_default_filename(data)
  if (!is.character(filename_pattern) || length(filename_pattern) != 1L ||
      is.na(filename_pattern) || !nzchar(trimws(filename_pattern))) {
    abort_quipu("errors.batch_invalid_filename_pattern")
  }
  filenames <- vapply(seq_len(nrow(data)), function(row) {
    values <- get_row_values(data, row, row_indices[[row]], language)
    sanitize_filename(fill_text_template(filename_pattern, values))
  }, character(1))
  folders <- .batch_folder_names(folder_pattern, data, row_indices, language)
  # Names only need to be unique inside their own folder.
  keyed <- make_unique_names(ifelse(nzchar(folders),
                                    paste0(folders, "/", filenames), filenames))
  filenames <- sub("^.*/", "", keyed)

  if (!dir.exists(output_dir) &&
      !dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)) {
    abort_quipu("errors.batch_output_directory_failed")
  }
  paths <- .batch_output_paths(output_dir, formats)
  private_docx <- NULL
  if (identical(template_type, "word") && !"docx" %in% formats) {
    private_docx <- tempfile("quipu_docx_")
    if (!dir.create(private_docx)) {
      abort_quipu("errors.batch_output_directory_failed")
    }
    on.exit(unlink(private_docx, recursive = TRUE, force = TRUE), add = TRUE)
  }
  docx_dir <- if (!is.null(private_docx)) private_docx else paths[["docx"]]

  render_types <- if (identical(template_type, "word")) {
    .resolve_field_render_types(fields, render_as)
  } else character()
  needs_images <- if (identical(template_type, "word")) {
    any(render_types == "image")
  } else {
    any(vapply(elements, function(element) identical(element$type, "image"),
               logical(1)))
  }
  if (needs_images) {
    if (is.null(image_cache_dir)) {
      image_cache_dir <- create_image_cache()
      on.exit(clear_image_cache(image_cache_dir), add = TRUE)
    } else {
      .validate_image_cache(image_cache_dir)
    }
  }
  qr_cache <- if (identical(template_type, "image") &&
                  any(vapply(elements, function(element)
                    identical(element$type, "qr"), logical(1)))) {
    new.env(hash = TRUE, parent = emptyenv())
  } else NULL
  # Reuse unchanged background and image layers only within this batch.
  render_cache <- if (identical(template_type, "image")) {
    new.env(hash = TRUE, parent = emptyenv())
  } else NULL
  errors <- if (needs_images) .prevalidate_batch_image_urls(
    data, template_type, fields, render_as, elements, image_cache_dir,
    row_indices = row_indices, language = language
  ) else .batch_empty_errors()

  bad_rows <- errors$batch_row
  files <- character()
  completed_docx <- character()
  completed_indices <- integer()
  completed_positions <- integer()
  completed_folders <- character()
  for (row in seq_len(nrow(data))) {
    index <- row_indices[[row]]
    if (row %in% bad_rows) {
      if (is.function(progress)) progress(row, nrow(data))
      next
    }
    values <- get_row_values(data, row, index, language)
    created <- character()
    failure <- tryCatch({
      if (identical(template_type, "word")) {
        output <- file.path(.batch_folder_path(docx_dir, folders[[row]]),
                            paste0(filenames[[row]], ".docx"))
        if (file.exists(output)) abort_quipu("errors.batch_output_exists")
        created <- c(created, output)
        .fill_docx_template_impl(
          template, values, output, docx_fields = fields,
          qr_size_cm = qr_size_cm,
          qr_background = qr_background, qr_color = qr_color,
          qr_border = qr_border, render_as = render_as,
          image_fit = image_fit, image_width_cm = image_width_cm,
          image_height_cm = image_height_cm, image_options = image_options,
          image_cache_dir = image_cache_dir,
          allow_local_images = allow_local_images
        )
        if (!file.exists(output) || !isTRUE(file.info(output)$size > 0)) {
          abort_quipu("errors.batch_generation_failed")
        }
        completed_docx <- c(completed_docx, output)
        completed_indices <- c(completed_indices, index)
        completed_positions <- c(completed_positions, row)
        completed_folders <- c(completed_folders, folders[[row]])
        if ("docx" %in% formats) files <- c(files, output)
      } else {
        image <- render_certificate(
          template, elements, values,
          output_width = dimensions[["width"]],
          image_cache_dir = image_cache_dir,
          allow_local_images = allow_local_images, language = language,
          qr_cache = qr_cache, render_cache = render_cache
        )
        density <- sprintf("%dx%d", as.integer(dpi), as.integer(dpi))
        for (format in formats) {
          output <- file.path(.batch_folder_path(paths[[format]], folders[[row]]),
                              paste0(filenames[[row]], ".", format))
          if (file.exists(output)) abort_quipu("errors.batch_output_exists")
          created <- c(created, output)
          if (identical(format, "png")) {
            magick::image_write(image, output, format = "png", density = density)
          } else if (identical(format, "jpg")) {
            magick::image_write(
              magick::image_background(image, "white", flatten = TRUE),
              output, format = "jpeg", quality = 92, density = density
            )
          } else {
            convert_image_to_pdf(image, output)
          }
          if (!file.exists(output) || !isTRUE(file.info(output)$size > 0)) {
            abort_quipu("errors.batch_generation_failed")
          }
        }
        files <- c(files, created)
      }
      NULL
    }, error = function(error) error)
    if (inherits(failure, "error")) {
      if (length(created)) unlink(created)
      errors <- .batch_add_condition_error(
        errors, index, failure, language, batch_row = row
      )
    }
    if (is.function(progress)) progress(row, nrow(data))
  }

  if (identical(template_type, "word") && "pdf" %in% formats &&
      length(completed_docx)) {
    prepared_dir <- tempfile("quipu_pdf_batch_")
    if (!dir.create(prepared_dir)) {
      abort_quipu("errors.batch_output_directory_failed")
    }
    on.exit(unlink(prepared_dir, recursive = TRUE, force = TRUE), add = TRUE)
    prepared <- character()
    prepared_indices <- integer()
    prepared_positions <- integer()
    prepared_folders <- character()
    for (i in seq_along(completed_docx)) {
      pdf_target <- file.path(
        .batch_folder_path(paths[["pdf"]], completed_folders[[i]]),
        paste0(tools::file_path_sans_ext(basename(completed_docx[[i]])),
               ".pdf")
      )
      if (file.exists(pdf_target)) {
        errors <- .batch_add_error(
          errors, completed_indices[[i]], "errors.batch_output_exists",
          language = language, batch_row = completed_positions[[i]]
        )
        next
      }
      target <- file.path(.batch_folder_path(prepared_dir, completed_folders[[i]]),
                          basename(completed_docx[[i]]))
      preparation <- tryCatch({
        if (!file.copy(completed_docx[[i]], target, overwrite = FALSE)) {
          abort_quipu("errors.batch_pdf_preparation_failed")
        }
        .prepare_docx_pdf_shapes(target)
        NULL
      }, error = function(error) error)
      if (inherits(preparation, "error")) {
        errors <- .batch_add_error(
          errors, completed_indices[[i]],
          "errors.batch_pdf_preparation_failed", language = language,
          batch_row = completed_positions[[i]]
        )
      } else {
        prepared <- c(prepared, target)
        prepared_indices <- c(prepared_indices, completed_indices[[i]])
        prepared_positions <- c(prepared_positions, completed_positions[[i]])
        prepared_folders <- c(prepared_folders, completed_folders[[i]])
      }
    }
    # Convert each subfolder separately so equal names never collide.
    for (folder in unique(prepared_folders)) {
      group <- which(prepared_folders == folder)
      pdf_dir <- .batch_folder_path(paths[["pdf"]], folder)
      conversion <- tryCatch(
        withCallingHandlers(
          convert_docx_to_pdf(prepared[group], pdf_dir, engine = pdf_engine),
          warning = function(warning) {
            if (inherits(warning, "quipu_condition")) {
              add_warning(warning$key, warning$parameters)
            } else {
              add_warning("warnings.batch_pdf_conversion")
            }
            invokeRestart("muffleWarning")
          }
        ),
        error = function(error) {
          add_warning("warnings.batch_pdf_conversion")
          character()
        }
      )
      for (i in group) {
        expected <- file.path(
          normalizePath(pdf_dir, winslash = "/", mustWork = TRUE),
          paste0(tools::file_path_sans_ext(basename(prepared[[i]])), ".pdf")
        )
        if (expected %in% conversion && file.exists(expected) &&
            isTRUE(file.info(expected)$size > 0)) {
          files <- c(files, expected)
        } else {
          errors <- .batch_add_error(
            errors, prepared_indices[[i]],
            "errors.batch_pdf_conversion_failed", language = language,
            batch_row = prepared_positions[[i]]
          )
        }
      }
    }
  }

  zip_path <- NULL
  if (isTRUE(compress) && length(files)) {
    root <- normalizePath(output_dir, winslash = "/", mustWork = TRUE)
    produced <- normalizePath(files, winslash = "/", mustWork = TRUE)
    if (any(!startsWith(produced, paste0(root, "/")))) {
      abort_quipu("errors.batch_output_outside_directory")
    }
    relatives <- substring(produced, nchar(root) + 2L)
    zip_path <- paste0(root, ".zip")
    if (file.exists(zip_path)) abort_quipu("errors.batch_output_exists")
    tryCatch(zip::zip(zip_path, files = relatives, root = root,
                      mode = "mirror"),
             error = function(error) abort_quipu("errors.batch_zip_failed"))
    if (!file.exists(zip_path) || !isTRUE(file.info(zip_path)$size > 0)) {
      abort_quipu("errors.batch_zip_failed")
    }
  }
  list(files = files, errors = errors, warnings = warnings,
       warning_keys = warning_keys, warning_parameters = warning_parameters,
       directory = output_dir, zip = zip_path)
}

#' Generate a single document from named field values
#'
#' @param template An existing DOCX or certificate background file.
#' @param values Named list containing one scalar per field.
#' @param output_dir Output directory.
#' @param ... Additional named arguments for `generate_batch()`.
#' @return The same result structure as `generate_batch()`.
#' @export
#' @examples
#' template <- file.path(quipu_examples(), "invitation_letter.docx")
#' fields <- get_template_fields(template)
#' values <- as.list(stats::setNames(fields, fields))
#' result <- generate_document(template, values, formats = "docx")
#' result$files
generate_document <- function(template, values,
                              output_dir = tempfile("quipu_document_"), ...) {
  if (!is.list(values) || !length(values) ||
      is.null(names(values)) || anyNA(names(values)) ||
      any(!nzchar(trimws(names(values)))) ||
      anyDuplicated(normalize_field_name(names(values))) ||
      any(!vapply(values, function(value) {
        is.atomic(value) && length(value) == 1L
      }, logical(1)))) {
    abort_quipu("errors.batch_invalid_single_values")
  }
  references <- attr(values, "quipu_image_refs")
  data <- as.data.frame(lapply(values, as.character),
                        stringsAsFactors = FALSE, check.names = FALSE)
  if (is.list(references) && length(references)) {
    records <- lapply(names(references), function(field) {
      reference <- references[[field]]
      if (!is.list(reference)) return(NULL)
      data.frame(
        field = field, data_row = 1L,
        source = reference$source %||% "excel",
        media_part = reference$media_part %||% "",
        status = "available", column = match(field, names(data)),
        stringsAsFactors = FALSE
      )
    })
    records <- Filter(Negate(is.null), records)
    if (length(records)) {
      attr(data, "quipu_image_refs") <- do.call(rbind, records)
      attr(data, "quipu_excel_file") <- references[[1L]]$xlsx_file
    }
  }
  generate_batch(data, template, output_dir = output_dir, ...)
}
