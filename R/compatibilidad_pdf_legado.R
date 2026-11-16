# Compatibilidad de nombres públicos: desde Quipu Fase 7 no se invocan
# Microsoft Word COM ni LibreOffice. El único motor DOCX -> PDF es dxpdf.
# Los argumentos antiguos se conservan para que los errores sean explícitos.

buscar_soffice <- function(ruta = NULL, estricto = FALSE) {
  # Función histórica: no buscar ni activar un convertidor retirado.
  ""
}

detectar_motor_pdf <- function(motor = "auto", soffice = NULL, permitir_word = FALSE) {
  motor <- match.arg(motor, c("auto", "dxpdf", "word", "libreoffice"))
  if (motor %in% c("word", "libreoffice")) return("")
  if (isTRUE(.ch_dxpdf_disponible())) "dxpdf" else ""
}

docx_a_pdf <- function(archivos, dir_salida = dirname(archivos[1]),
                       motor = "auto", soffice = NULL, permitir_word = FALSE,
                       word_timeout = NULL) {
  motor <- match.arg(motor, c("auto", "dxpdf", "word", "libreoffice"))
  if (motor %in% c("word", "libreoffice")) {
    stop("El motor PDF solicitado fue retirado. Quipu utiliza solamente dxpdf.",
         call. = FALSE)
  }
  if (!length(archivos)) return(character())
  if (!nzchar(detectar_motor_pdf("dxpdf"))) {
    stop("No se detectó dxpdf en Python. Instale dxpdf y vuelva a probar.",
         call. = FALSE)
  }
  res <- .ch_dxpdf_convertir(
    archivos, dir_salida,
    timeout_segundos = getOption("quipu.dxpdf_timeout",
                                getOption("chasqui.dxpdf_timeout", 15))
  )
  expected <- file.path(dir_salida, paste0(
    tools::file_path_sans_ext(basename(archivos)), ".pdf"))
  sizes <- file.info(expected)$size
  ok <- file.exists(expected) & !is.na(sizes) & sizes > 0
  if (!any(ok)) {
    stop("No fue posible convertir DOCX a PDF con dxpdf: ",
         paste(utils::tail(res$log, 3L), collapse = " "), call. = FALSE)
  }
  if (!all(ok)) {
    warning("Algunos PDF no pudieron convertirse con dxpdf: ",
            paste(utils::tail(res$log, 3L), collapse = " "), call. = FALSE)
  }
  expected[ok]
}

# API histórica de vista previa PNG: primero convierte mediante dxpdf.
# La rasterización posterior exige pdftoppm o soporte PDF en magick.
docx_a_png <- function(archivo, dir_salida = dirname(archivo)) {
  if (length(archivo) != 1L || !is.character(archivo) || is.na(archivo) ||
      !nzchar(archivo)) stop("Indique un único archivo DOCX.", call. = FALSE)
  dir.create(dir_salida, recursive = TRUE, showWarnings = FALSE)
  carpeta_pdf <- tempfile("quipu_png_pdf_")
  dir.create(carpeta_pdf)
  on.exit(unlink(carpeta_pdf, recursive = TRUE, force = TRUE), add = TRUE)
  pdf <- docx_a_pdf(archivo, carpeta_pdf, motor = "dxpdf")
  if (length(pdf) != 1L) stop("No se pudo obtener el PDF para la imagen.", call. = FALSE)
  objetivo <- file.path(dir_salida, paste0(
    tools::file_path_sans_ext(basename(archivo)), ".png"))
  if (file.exists(objetivo)) unlink(objetivo)
  comando <- unname(Sys.which("pdftoppm"))
  if (nzchar(comando)) {
    prefijo <- tools::file_path_sans_ext(objetivo)
    resultado <- tryCatch(processx::run(
      comando, c("-f", "1", "-singlefile", "-r", "150", "-png",
                 pdf[[1L]], prefijo), timeout = 30000,
      error_on_status = FALSE, cleanup_tree = TRUE
    ), error = identity)
    ok <- !inherits(resultado, "error") &&
      isTRUE(resultado$status == 0L) && file.exists(objetivo) &&
      isTRUE(file.info(objetivo)$size > 0)
    if (ok) return(objetivo)
  }
  error_raster <- tryCatch({
    imagen <- magick::image_read_pdf(pdf[[1L]], density = 150)
    if (!length(imagen)) stop("El PDF no contiene páginas.")
    magick::image_write(imagen[1L], path = objetivo, format = "png")
    NULL
  }, error = function(e) conditionMessage(e))
  if (!is.null(error_raster) || !file.exists(objetivo) ||
      !isTRUE(file.info(objetivo)$size > 0)) {
    stop("No se pudo rasterizar la primera página del PDF. ",
         "Instale pdftoppm o habilite lectura PDF en magick. ",
         if (is.null(error_raster)) "" else error_raster, call. = FALSE)
  }
  objetivo
}
