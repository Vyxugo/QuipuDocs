# Standalone smoke checks for the benchmark helper.

source("dev/benchmarks/benchmark_quipu.R", local = TRUE)
stopifnot(identical(.benchmark_validate_rows(c(1, 2, 2), 5), c(1L, 2L)))
stopifnot(inherits(try(.benchmark_validate_rows(6, 5), silent = TRUE), "try-error"))
stopifnot(is.finite(.benchmark_elapsed(function() 1)$seconds))

if (!"quipu" %in% loadedNamespaces()) {
  stop("Run devtools::load_all() before the smoke test.", call. = FALSE)
}
source_file <- tempfile(fileext = ".csv")
utils::write.csv(data.frame(
  fecha = "13/10/2026", nombre = "Test Person", cargo = "Analyst",
  institucion = "Test Organization", asunto = "Benchmark test",
  enlace = "https://example.org", imagen = "",
  check.names = FALSE, stringsAsFactors = FALSE
), source_file, row.names = FALSE, fileEncoding = "UTF-8")

certificate <- run_quipu_benchmark(
  "certificate", source = source_file, rows = 1L,
  sheet = 1L, dpi = 72L,
  output_root = tempfile("quipu_benchmark_smoke_certificate_")
)
stopifnot(any(certificate$phase == "total_generation" &
              certificate$successful == 1L, na.rm = TRUE))

if (nzchar(quipu::detect_pdf_engine("dxpdf"))) {
  word <- run_quipu_benchmark(
    "word", source = source_file, rows = 1L,
    sheet = 1L, word_render_as = character(),
    output_root = tempfile("quipu_benchmark_smoke_word_")
  )
  stopifnot(any(word$phase == "total_generation" &
                word$successful == 1L, na.rm = TRUE))
} else {
  message("Word smoke check skipped: dxpdf is not available.")
}
message("Benchmark smoke checks passed.")
