# Standalone PDF benchmarks for the Quipu generators.

.benchmark_require_quipu <- function() {
  if (!"quipu" %in% loadedNamespaces()) {
    stop("Load Quipu first with devtools::load_all().", call. = FALSE)
  }
}

.benchmark_validate_rows <- function(rows, available) {
  if (!is.numeric(rows) || !length(rows) || anyNA(rows) ||
      any(!is.finite(rows)) || any(rows != floor(rows)) ||
      any(rows < 1L) || any(rows > available)) {
    stop(sprintf("Choose whole-number row counts between 1 and %d.", available),
         call. = FALSE)
  }
  unique(as.integer(rows))
}

.benchmark_elapsed <- function(action) {
  start <- proc.time()[["elapsed"]]
  value <- action()
  list(value = value, seconds = as.numeric(proc.time()[["elapsed"]] - start))
}

# Match existing field names without changing the input spreadsheet.
.benchmark_word_data <- function(data, template, field_sources) {
  fields <- quipu::get_template_fields(template)
  sources <- quipu::auto_map_fields(fields, names(data))
  if (length(field_sources)) {
    if (!is.character(field_sources) || is.null(names(field_sources)) ||
        anyNA(field_sources) || any(!nzchar(names(field_sources))) ||
        any(!names(field_sources) %in% fields) ||
        any(!field_sources %in% names(data))) {
      stop("field_sources must map template field names to existing data columns.",
           call. = FALSE)
    }
    sources[names(field_sources)] <- field_sources
  }
  mapping <- lapply(sources, function(source) {
    if (identical(source, "__manual__")) {
      list(origin = "manual", value = "")
    } else {
      list(origin = "column", value = source)
    }
  })
  quipu::apply_field_mapping(data, fields, mapping, language = "es")
}

# Supply fields used by the bundled example certificate design.
.benchmark_certificate_data <- function(data) {
  aliases <- c(participante = "nombre", rol = "cargo", capacitacion = "asunto",
               detalle = "institucion", firmante = "nombre",
               cargo_firmante = "cargo")
  for (field in names(aliases)) {
    if (!field %in% names(data) && aliases[[field]] %in% names(data)) {
      data[[field]] <- data[[aliases[[field]]]]
    }
  }
  data
}

.benchmark_result_row <- function(mode, kind, rows, phase, seconds,
                                  successful = NA_integer_, errors = NA_integer_,
                                  output_dir = "") {
  data.frame(mode = mode, generator = kind, rows = rows, phase = phase,
             seconds = round(seconds, 3), successful = successful,
             errors = errors, output_dir = output_dir,
             stringsAsFactors = FALSE)
}

.benchmark_stage_word <- function(data, template, output_dir, render_as,
                                  qr_background, qr_border) {
  docx_dir <- file.path(output_dir, "docx")
  prepared_dir <- file.path(output_dir, "prepared")
  pdf_dir <- file.path(output_dir, "PDF")
  for (dir in c(docx_dir, prepared_dir, pdf_dir)) {
    dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  }
  cache <- quipu::create_image_cache()
  on.exit(quipu::clear_image_cache(cache), add = TRUE)
  docx <- file.path(docx_dir, sprintf("%04d.docx", seq_len(nrow(data))))
  fill <- .benchmark_elapsed(function() {
    for (i in seq_along(docx)) {
      values <- quipu:::get_row_values(data, i, i, "es")
      quipu::fill_docx_template(
        template, values, docx[[i]], qr_background = qr_background,
        qr_border = qr_border, render_as = render_as,
        image_cache_dir = cache, allow_local_images = FALSE
      )
    }
  })
  prepared <- file.path(prepared_dir, basename(docx))
  prepare <- .benchmark_elapsed(function() {
    for (i in seq_along(docx)) {
      if (!file.copy(docx[[i]], prepared[[i]])) {
        stop("Failed to copy DOCX before PDF preparation.", call. = FALSE)
      }
      quipu:::.prepare_docx_pdf_shapes(prepared[[i]])
    }
  })
  convert <- .benchmark_elapsed(function() {
    quipu::convert_docx_to_pdf(prepared, pdf_dir, engine = "dxpdf")
  })
  if (length(convert$value) != length(docx)) {
    stop("Not all prepared DOCX files converted to PDF.", call. = FALSE)
  }
  zip_file <- file.path(output_dir, "documents.zip")
  package <- .benchmark_elapsed(function() {
    zip::zip(zip_file, files = file.path("PDF", basename(convert$value)),
             root = output_dir, mode = "mirror")
  })
  if (!file.exists(zip_file)) stop("ZIP was not created.", call. = FALSE)
  c(docx = fill$seconds, prepare_docx = prepare$seconds,
    dxpdf = convert$seconds, zip = package$seconds)
}

.benchmark_stage_certificate <- function(data, background, elements,
                                         output_dir, dpi) {
  pdf_dir <- file.path(output_dir, "PDF")
  dir.create(pdf_dir, recursive = TRUE, showWarnings = FALSE)
  width <- quipu:::.certificate_pixel_dimensions(background, dpi)[["width"]]
  cache <- quipu::create_image_cache()
  on.exit(quipu::clear_image_cache(cache), add = TRUE)
  render_seconds <- 0
  pdf_seconds <- 0
  for (i in seq_len(nrow(data))) {
    values <- quipu:::get_row_values(data, i, i, "es")
    render <- .benchmark_elapsed(function() {
      quipu::render_certificate(background, elements, values,
        output_width = width, image_cache_dir = cache,
        allow_local_images = FALSE, language = "es")
    })
    render_seconds <- render_seconds + render$seconds
    output <- file.path(pdf_dir, sprintf("%04d.pdf", i))
    pdf <- .benchmark_elapsed(function() {
      quipu::convert_image_to_pdf(render$value, output)
    })
    pdf_seconds <- pdf_seconds + pdf$seconds
  }
  zip_file <- file.path(output_dir, "documents.zip")
  package <- .benchmark_elapsed(function() {
    zip::zip(zip_file, files = file.path("PDF", list.files(pdf_dir)),
             root = output_dir, mode = "mirror")
  })
  if (!file.exists(zip_file)) stop("ZIP was not created.", call. = FALSE)
  c(render_certificate = render_seconds,
    pdf_write = pdf_seconds, zip = package$seconds)
}

# Benchmark the current Quipu pipeline without modifying its implementation.
run_quipu_benchmark <- function(generator = c("word", "certificate"),
                                source, rows = c(10L, 50L, 200L),
                                mode = c("batch", "stages"),
                                sheet = "Hoja 2", private = FALSE,
                                word_template = "tests/testthat/fixtures/word_qr_shape.docx",
                                certificate_background = "inst/templates/certificate_background.png",
                                certificate_design = "inst/templates/certificate_design.json",
                                dpi = 300L, field_sources = character(),
                                word_render_as = c(imagen = "image"),
                                qr_background = "white", qr_border = "match",
                                output_root = file.path(tempdir(), "quipu_benchmarks"),
                                profile = FALSE) {
  .benchmark_require_quipu()
  generator <- match.arg(generator)
  mode <- match.arg(mode)
  if (!is.character(source) || length(source) != 1L ||
      is.na(source) || !nzchar(source)) stop("source is required.", call. = FALSE)
  if (!is.logical(profile) || length(profile) != 1L || is.na(profile)) {
    stop("profile must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.numeric(dpi) || length(dpi) != 1L || is.na(dpi) ||
      dpi < 72 || dpi > 1200 || dpi != floor(dpi)) {
    stop("dpi must be a whole number from 72 to 1200.", call. = FALSE)
  }
  dir.create(output_root, recursive = TRUE, showWarnings = FALSE)
  output_root <- normalizePath(output_root, winslash = "/", mustWork = TRUE)
  loaded <- .benchmark_elapsed(function() {
    quipu::read_data(source, sheet = sheet, private = private, language = "es")
  })
  data <- loaded$value
  counts <- .benchmark_validate_rows(rows, nrow(data))
  template <- if (identical(generator, "word")) word_template else certificate_background
  if (!file.exists(template)) stop("Template path does not exist.", call. = FALSE)
  if (identical(generator, "word")) {
    data <- .benchmark_word_data(data, word_template, field_sources)
    elements <- NULL
  } else {
    if (!file.exists(certificate_design)) {
      stop("Certificate design JSON does not exist.", call. = FALSE)
    }
    elements <- quipu::read_design(certificate_design)
    data <- .benchmark_certificate_data(data)
  }
  results <- list(.benchmark_result_row(mode, generator, nrow(data),
                                        "load_data", loaded$seconds))
  for (count in counts) {
    sample <- data[seq_len(count), , drop = FALSE]
    directory <- tempfile(sprintf("%s_%s_%03d_", generator, mode, count),
                          tmpdir = output_root)
    dir.create(directory, recursive = TRUE)
    cat(sprintf("\n%s %s: %d rows | %s\n", generator, mode, count,
                if (identical(generator, "word")) "dxpdf" else paste(dpi, "DPI")))
    if (identical(mode, "batch")) {
      profile_file <- file.path(directory, "rprof.out")
      if (profile) Rprof(profile_file, interval = 0.02)
      measured <- tryCatch(.benchmark_elapsed(function() {
        quipu::generate_batch(
          sample, template, output_dir = file.path(directory, "documents"),
          formats = "pdf", filename_pattern = "{{n}}_document",
          elements = elements, compress = TRUE,
          render_as = if (identical(generator, "word")) word_render_as else NULL,
          qr_background = qr_background, qr_border = qr_border,
          allow_local_images = FALSE, pdf_engine = "dxpdf", dpi = dpi,
          language = "es"
        )
      }), finally = if (profile) Rprof(NULL))
      batch <- measured$value
      pdf_count <- sum(grepl("\\.pdf$", batch$files, ignore.case = TRUE) &
                         file.exists(batch$files))
      error_count <- nrow(batch$errors)
      if (error_count > 0L) {
        utils::write.csv(batch$errors[, c("row", "error_key"), drop = FALSE],
                         file.path(directory, "batch_errors.csv"), row.names = FALSE)
      }
      if (pdf_count != count || error_count != 0L ||
          is.null(batch$zip) || !file.exists(batch$zip)) {
        warning(sprintf("Incomplete batch: %d/%d PDFs, %d errors. See %s",
                        pdf_count, count, error_count, directory),
                call. = FALSE)
      }
      results[[length(results) + 1L]] <-
        .benchmark_result_row(mode, generator, count, "total_generation",
                              measured$seconds, pdf_count, error_count, directory)
      if (profile) {
        sampled <- tryCatch(summaryRprof(profile_file)$by.total,
                            error = function(e) NULL)
        if (is.data.frame(sampled) && nrow(sampled)) {
          utils::write.csv(head(sampled, 40L),
                           file.path(directory, "r_profile_top.csv"),
                           row.names = TRUE, fileEncoding = "UTF-8")
        }
      }
    } else {
      measured <- .benchmark_elapsed(function() {
        if (identical(generator, "word")) {
          .benchmark_stage_word(sample, template, directory,
                                word_render_as, qr_background, qr_border)
        } else {
          .benchmark_stage_certificate(sample, template, elements,
                                       directory, dpi)
        }
      })
      for (phase in names(measured$value)) {
        results[[length(results) + 1L]] <-
          .benchmark_result_row(mode, generator, count, phase,
                                measured$value[[phase]], count, 0L, directory)
      }
      results[[length(results) + 1L]] <-
        .benchmark_result_row(mode, generator, count, "total_stages",
                              measured$seconds, count, 0L, directory)
    }
    cat(sprintf("Completed %d documents in %.1f s\n", count, measured$seconds))
  }
  report <- do.call(rbind, results)
  report_file <- file.path(output_root,
                          sprintf("benchmark_%s_%s_%s.csv", generator, mode,
                                  format(Sys.time(), "%Y%m%d_%H%M%S")))
  utils::write.csv(report, report_file, row.names = FALSE,
                   fileEncoding = "UTF-8")
  print(report[, c("generator", "rows", "phase", "seconds", "successful")],
        row.names = FALSE)
  cat("Report:", report_file, "\n")
  invisible(report)
}
