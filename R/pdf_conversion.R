# DOCX conversion uses dxpdf; the first PDF page can be rasterized to PNG.

#' Detect the supported DOCX-to-PDF engine
#'
#' Quipu uses dxpdf through Python for PDF conversion.
#'
#' @param engine `"auto"` or `"dxpdf"`.
#' @return `"dxpdf"` if available, otherwise an empty string.
#' @export
detect_pdf_engine <- function(engine = "auto") {
  if (!is.character(engine) || length(engine) != 1L || is.na(engine) ||
      !engine %in% c("auto", "dxpdf")) {
    abort_quipu("errors.pdf_invalid_engine")
  }
  if (.is_dxpdf_available()) "dxpdf" else ""
}

#' Convert Word documents to PDF
#'
#' Uses the local dxpdf engine. Inputs with identical destination base names
#' are rejected to avoid overwriting generated documents.
#'
#' @param files Vector of existing DOCX file paths.
#' @param output_dir Destination folder, by default beside the first document.
#' @param engine `"auto"` or `"dxpdf"`.
#' @return Character vector of successful PDF output paths.
#' @export
convert_docx_to_pdf <- function(files, output_dir = NULL, engine = "auto") {
  if (!is.character(files) || anyNA(files) || any(!nzchar(trimws(files)))) {
    abort_quipu("errors.pdf_invalid_docx_files")
  }
  if (!length(files)) return(character())
  if (is.null(output_dir)) output_dir <- dirname(files[[1L]])
  if (!is.character(output_dir) || length(output_dir) != 1L ||
      is.na(output_dir) || !nzchar(trimws(output_dir))) {
    abort_quipu("errors.pdf_invalid_output_directory")
  }
  if (anyDuplicated(tolower(basename(files)))) {
    abort_quipu("errors.pdf_duplicate_output_names")
  }
  if (!nzchar(detect_pdf_engine(engine))) {
    abort_quipu("errors.pdf_engine_missing")
  }
  if (any(!file.exists(files) | dir.exists(files) | !grepl("\\.docx$", files,
                                                       ignore.case = TRUE))) {
    abort_quipu("errors.pdf_invalid_docx_files")
  }
  result <- .convert_docx_with_dxpdf(
    files, output_dir,
    timeout_seconds = getOption("quipu.dxpdf_timeout", 15)
  )
  expected <- file.path(normalizePath(output_dir, winslash = "/",
                                      mustWork = TRUE), paste0(
    tools::file_path_sans_ext(basename(files)), ".pdf"))
  valid <- expected %in% result$outputs
  if (!any(valid)) abort_quipu("errors.pdf_conversion_failed")
  if (!all(valid)) warn_quipu("warnings.pdf_partial_conversion")
  expected[valid]
}

#' Rasterize the first page of a Word document as PNG
#'
#' Converts with dxpdf and uses `pdftoppm` or the PDF support of magick.
#'
#' @param file One DOCX file path.
#' @param output_dir Folder for the PNG output.
#' @return Path to the resulting PNG file.
#' @export
convert_docx_to_png <- function(file, output_dir = dirname(file)) {
  if (length(file) != 1L || !is.character(file) || is.na(file) ||
      !nzchar(file)) abort_quipu("errors.pdf_invalid_docx_files")
  if (!is.character(output_dir) || length(output_dir) != 1L ||
      is.na(output_dir) || !nzchar(trimws(output_dir))) {
    abort_quipu("errors.pdf_invalid_output_directory")
  }
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  directory_pdf <- tempfile("quipu_png_pdf_")
  dir.create(directory_pdf)
  on.exit(unlink(directory_pdf, recursive = TRUE, force = TRUE), add = TRUE)
  pdf <- convert_docx_to_pdf(file, directory_pdf, engine = "dxpdf")
  if (length(pdf) != 1L) abort_quipu("errors.pdf_png_source_missing")
  destination <- file.path(output_dir, paste0(
    tools::file_path_sans_ext(basename(file)), ".png"))
  if (file.exists(destination)) unlink(destination)
  command <- unname(Sys.which("pdftoppm"))
  if (nzchar(command)) {
    prefix <- tools::file_path_sans_ext(destination)
    result <- tryCatch(processx::run(
      command, c("-f", "1", "-singlefile", "-r", "150", "-png",
                 pdf[[1L]], prefix), timeout = 30000,
      error_on_status = FALSE, cleanup_tree = TRUE
    ), error = identity)
    ok <- !inherits(result, "error") &&
      isTRUE(result$status == 0L) && file.exists(destination) &&
      isTRUE(file.info(destination)$size > 0)
    if (ok) return(destination)
  }
  raster_error <- tryCatch({
    image <- magick::image_read_pdf(pdf[[1L]], density = 150)
    if (!length(image)) abort_quipu("errors.pdf_no_pages")
    magick::image_write(image[1L], path = destination, format = "png")
    NULL
  }, error = function(e) conditionMessage(e))
  if (!is.null(raster_error) || !file.exists(destination) ||
      !isTRUE(file.info(destination)$size > 0)) {
    abort_quipu("errors.pdf_raster_failed")
  }
  destination
}
