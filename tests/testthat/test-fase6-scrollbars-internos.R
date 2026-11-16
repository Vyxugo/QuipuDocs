# Fase 6 — barras de desplazamiento internas finas y temporales.
.leer_scrollbar_asset <- function(nombre) {
  ruta <- system.file('app', 'www', nombre, package = 'quipu')
  expect_true(nzchar(ruta), info = paste('Recurso empaquetado:', nombre))
  paste(readLines(ruta, warn = FALSE, encoding = 'UTF-8'), collapse = '\n')
}

test_that('los contenedores de DATA, Word y Certificate usan barras discretas', {
  css <- .leer_scrollbar_asset('quipu.css')
  for (selector in c('.qp-data-page .qp-data-import > .card-body',
                     '.qp-data-page .qp-data-preview .ch-data-table-area',
                     '.ch-data-table-area .dataTables_scrollBody',
                     '.ch-word-side-body', '.ch-studio-sidebar-body',
                     '.ch-studio-viewport', '.ch-studio-export.is-studio-drawer',
                     '.modal .modal-body')) {
    expect_match(css, selector, fixed = TRUE, info = selector)
  }
  expect_match(css, 'width: 6px;', fixed = TRUE)
  expect_match(css, 'height: 6px;', fixed = TRUE)
  expect_match(css, '::-webkit-scrollbar-thumb', fixed = TRUE)
  expect_match(css, 'scrollbar-color: transparent transparent;', fixed = TRUE)
  expect_match(css, '(forced-colors: active)', fixed = TRUE)
})

test_that('el efecto visual no elimina el scroll de la página o de los documentos', {
  js <- .leer_scrollbar_asset('quipu.js')
  expect_match(js, 'Fase 6: scrollbars internos de Quipu', fixed = TRUE)
  expect_match(js, "document.addEventListener('scroll'", fixed = TRUE)
  expect_match(js, 'capture: true', fixed = TRUE)
  expect_match(js, 'qp-scroll-active', fixed = TRUE)
  expect_match(js, 'IDLE_MS = 1250', fixed = TRUE)
  expect_false(grepl('preventDefault\\(', substring(js, regexpr('Fase 6: scrollbars internos de Quipu', js)), perl = TRUE))
  targets <- strsplit(
    strsplit(js, 'const SCROLL_TARGETS = [', fixed = TRUE)[[1]][2],
    '].join', fixed = TRUE)[[1]][1]
  expect_false(grepl("'html'", targets, fixed = TRUE))
  expect_false(grepl("'body'", targets, fixed = TRUE))
  expect_false(grepl('chasqui-pdf-viewer', targets, fixed = TRUE))
})
