test_that("A manuscript without Word styles is recognized", {
  parts <- read_manuscript(.ms_test_docx(.ms_unstyled_blocks()))
  role_of <- function(start) parts$role[startsWith(parts$text, start)][[1L]]
  expect_identical(role_of("Effect of imaginary"), "title")
  expect_identical(role_of("Ana Prueba1"), "authors")
  expect_identical(role_of("1 Faculty"), "affiliation")
  expect_identical(role_of("* Corresponding"), "correspondence")
  expect_identical(role_of("Funding"), "back_heading")
  expect_identical(role_of("No funding"), "back_text")
  expect_identical(role_of("Abstract"), "abstract_heading")
  expect_identical(role_of("Keywords"), "keywords")
  expect_identical(role_of("1. Introduction"), "heading1")
  expect_identical(role_of("2.1 Study site"), "heading2")
  expect_identical(role_of("3. Results and discussion"), "heading1")
  expect_identical(role_of("a=b+c"), "equation")
  expect_identical(role_of("Table 1. Invented"), "table_caption")
  expect_identical(role_of("Table 1 shows"), "body")
  expect_identical(role_of("Note. Values"), "table_note")
  expect_identical(role_of("References"), "reference_heading")
  expect_identical(role_of("Ejemplo, L."), "reference")
  expect_identical(role_of("Dear Editor"), "exclude")
  expect_identical(role_of("We submit"), "exclude")
  expect_identical(parts$status[startsWith(parts$text, "We submit")], "sure")
})

test_that("Spanish manuscripts are recognized", {
  p <- .ms_test_paragraph
  parts <- read_manuscript(.ms_test_docx(c(
    p("Efecto de una luz imaginaria en plantas inventadas"),
    p("Ana Prueba, Luis Ejemplo"), p("Universidad Inventada, Facultad de Pruebas"),
    p("RESUMEN"), p(.ms_long), p("Palabras clave: luz; plantas"),
    p("INTRODUCCI\u00d3N"), p(.ms_long), p("MATERIALES Y M\u00c9TODOS"), p(.ms_long),
    p("RESULTADOS"), p(.ms_long), p("Cuadro 1. Valores inventados."), .ms_test_table(),
    p("CONCLUSIONES"), p(.ms_long), p("REFERENCIAS BIBLIOGR\u00c1FICAS"),
    p("Prueba, A. (2020). Un art\u00edculo inventado."))))
  expect_identical(parts$role, c("title", "authors", "affiliation",
    "abstract_heading", "abstract", "keywords", "heading1", "body", "heading1",
    "body", "heading1", "body", "table_caption", "table", "heading1", "body",
    "reference_heading", "reference"))
})

test_that("Uncertain parts are marked for review instead of guessed silently", {
  p <- .ms_test_paragraph
  parts <- read_manuscript(.ms_test_docx(c(p("Invented title of the work"),
    p("Abstract"), p(.ms_long), p("Introduction"), p(.ms_long),
    p("A possible subheading", bold = TRUE), p(.ms_long))))
  doubtful <- parts[parts$text == "A possible subheading", ]
  expect_identical(doubtful$role, "heading2")
  expect_identical(doubtful$status, "review")
})

test_that("An empty manuscript is reported", {
  expect_error(read_manuscript(.ms_test_docx(.ms_test_paragraph())),
               class = "quipu_error")
})
