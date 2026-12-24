# Build one page per exported function inside the hand-authored website.
#
# Each page reuses the header, navigation and footer of docs/functions.html, so
# visitors stay on the main site instead of jumping to the pkgdown reference.
# Run from the package root after updating the roxygen documentation:
#
#   Rscript dev/build_site_reference.R

site_dir <- "docs"
out_dir <- file.path(site_dir, "reference")
template_file <- file.path(site_dir, "functions.html")

read_utf8 <- function(path) {
  paste(readLines(path, encoding = "UTF-8", warn = FALSE), collapse = "\n")
}

write_utf8 <- function(text, path) {
  con <- file(path, open = "wb")
  on.exit(close(con))
  writeBin(charToRaw(enc2utf8(text)), con)
}

html_escape <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}

# Prefix relative URLs with ../ because pages live one folder deeper.
relocate_urls <- function(html) {
  gsub('((?:href|src)=")(?!https?:|mailto:|#|/|data:)', "\\1../", html,
       perl = TRUE)
}

template <- read_utf8(template_file)
main_start <- regexpr('<main id="main">', template, fixed = TRUE)
footer_start <- regexpr('<footer class="site-footer">', template, fixed = TRUE)
if (main_start < 0 || footer_start < 0) {
  stop("Could not find <main> or <footer> in docs/functions.html.")
}
header <- relocate_urls(substr(template, 1L, main_start - 1L))
footer <- relocate_urls(substr(template, footer_start, nchar(template)))

# Read the repository, not an installed copy that may be older.
exports <- parseNamespaceFile(basename(getwd()), dirname(getwd()))$exports
rd_db <- tools::Rd_db(dir = ".")
topic_of <- function(rd) {
  tags <- vapply(rd, function(x) attr(x, "Rd_tag"), character(1))
  vapply(rd[tags == "\\alias"], function(x) as.character(x[[1]]), character(1))
}
aliases <- lapply(rd_db, topic_of)

section_keys <- c(
  "Description" = "ref.description", "Usage" = "ref.usage",
  "Arguments" = "ref.arguments", "Details" = "ref.details",
  "Value" = "ref.value", "Examples" = "ref.examples",
  "See Also" = "ref.seealso", "Note" = "ref.note",
  "References" = "ref.references", "Author(s)" = "ref.authors"
)
section_es <- c(
  "Description" = "Descripción", "Usage" = "Uso",
  "Arguments" = "Argumentos", "Details" = "Detalles",
  "Value" = "Valor devuelto", "Examples" = "Ejemplos",
  "See Also" = "Ver también", "Note" = "Nota",
  "References" = "Referencias", "Author(s)" = "Autores"
)

rd_body <- function(rd, topic_files) {
  html <- paste(capture.output(
    tools::Rd2HTML(rd, out = "", fragment = TRUE, package = "QuipuDocs")
  ), collapse = "\n")
  # Title and name are shown in the page hero instead.
  html <- sub("(?s)^.*?<h3>Description</h3>", "<h3>Description</h3>", html,
              perl = TRUE)
  for (heading in names(section_keys)) {
    html <- gsub(
      paste0("<h3>", heading, "</h3>"),
      sprintf('</section>\n<section class="ref-section"><h2><span data-i18n="%s">%s</span></h2>',
              section_keys[[heading]], section_es[[heading]]),
      html, fixed = TRUE
    )
  }
  html <- sub("^\\s*</section>\n", "", html)
  # Keep links to topics of this package; drop links to other help pages.
  html <- gsub('<a href="[^"]*/([A-Za-z0-9_.]+)\\.html">',
               '<a data-topic="\\1">', html)
  for (topic in names(topic_files)) {
    html <- gsub(sprintf('<a data-topic="%s">', topic),
                 sprintf('<a href="%s">', topic_files[[topic]]), html,
                 fixed = TRUE)
  }
  html <- gsub('<a data-topic="[^"]*">([^<]*)</a>', "\\1", html)
  html <- gsub('<table role = "presentation">', '<table class="ref-args">',
               html, fixed = TRUE)
  paste0(html, "</section>")
}

dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
old_pages <- list.files(out_dir, pattern = "[.]html$", full.names = TRUE)
unlink(old_pages)

topic_files <- list()
pages <- list()
for (file in names(rd_db)) {
  rd <- rd_db[[file]]
  documented <- intersect(aliases[[file]], exports)
  if (!length(documented)) next
  page <- paste0(tools::file_path_sans_ext(file), ".html")
  for (topic in aliases[[file]]) topic_files[[topic]] <- page
  pages[[page]] <- list(rd = rd, topics = documented)
}

for (page in names(pages)) {
  rd <- pages[[page]]$rd
  tags <- vapply(rd, function(x) attr(x, "Rd_tag"), character(1))
  title <- trimws(paste(unlist(rd[[which(tags == "\\title")[1]]]),
                        collapse = ""))
  name <- pages[[page]]$topics[[1]]
  page_header <- sub("<title>[^<]*</title>",
                     sprintf("<title>%s() · Quipu</title>", name), header)
  page_header <- sub('content="Funciones actuales[^"]*"',
                     sprintf('content="%s"', html_escape(title)), page_header)
  page_header <- sub('content="Funciones de Quipu"',
                     sprintf('content="%s() · Quipu"', name), page_header)
  page_header <- sub('data-page="functions"',
                     'data-page="functions" data-subpage="reference"',
                     page_header, fixed = TRUE)
  hero <- sprintf(paste0(
    '<main id="main"><section class="subpage-hero gradient-features">',
    '<div class="container"><p class="ref-back"><a href="../functions.html#api">',
    '<span aria-hidden="true">←</span> <span data-i18n="ref.back">',
    "Volver a funciones</span></a></p><h1><code>%s()</code></h1>",
    "<p>%s</p></div></section>\n"), name, html_escape(title))
  body <- sprintf(paste0(
    '<section class="section-pad ref-page"><div class="container guide-content">',
    '<p class="ref-lang-note" data-i18n="ref.note.lang">La documentación ',
    "técnica de las funciones está en inglés.</p>\n%s\n</div></section></main>\n"),
    rd_body(rd, topic_files))
  write_utf8(paste0(page_header, hero, body, footer),
             file.path(out_dir, page))
}

# Point the function index on functions.html to the new pages.
index <- read_utf8(template_file)
for (topic in names(topic_files)) {
  index <- gsub(
    sprintf('href="(?:api/)?reference/[A-Za-z0-9_.]+\\.html"><code>%s\\(\\)</code>',
            gsub(".", "\\.", topic, fixed = TRUE)),
    sprintf('href="reference/%s"><code>%s()</code>', topic_files[[topic]], topic),
    index, perl = TRUE
  )
}
write_utf8(paste0(index, if (!grepl("\n$", index)) "\n"), template_file)

message("Wrote ", length(pages), " reference pages to ", out_dir)
