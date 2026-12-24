# Format a manuscript with the Word template of a journal

ms_parts <- reactiveVal(NULL)
ms_journal <- reactiveVal(NULL)
ms_styles <- reactiveVal(character())
ms_result <- reactiveVal(NULL)
ms_error <- reactiveVal(NULL)
ms_files <- reactiveValues(manuscript = NULL, template = NULL, name = "manuscript",
                           template_name = NULL)
ms_preview <- new.env(parent = emptyenv())
ms_preview$pdf <- NULL
ms_preview$revision <- 0L

ms_role_choices <- reactive({
  roles <- QuipuDocs:::.manuscript_roles
  stats::setNames(roles, vapply(roles, function(role)
    t(paste0("ui.manuscript.role.", role)), character(1)))
})

ms_preview_url <- session$registerDataObj(
  "quipu_manuscript_pdf", ms_preview, function(data, req) {
    if (is.null(data$pdf) || !file.exists(data$pdf))
      return(list(status = 404L, headers = list("Cache-Control" = "no-store"),
                  body = "Preview is not available."))
    list(status = 200L, headers = list("Content-Type" = "application/pdf",
      "Cache-Control" = "no-store", "X-Content-Type-Options" = "nosniff"),
      body = readBin(data$pdf, what = "raw", n = file.info(data$pdf)$size))
  })

# Any new input makes the previous document obsolete.
ms_reset_result <- function() {
  ms_result(NULL)
  ms_error(NULL)
}

ms_load_manuscript <- function(source, name) {
  ms_reset_result()
  ms_parts(NULL)
  ms_files$manuscript <- NULL
  outcome <- tryCatch({
    path <- source()
    parts <- withProgress(message = t("ui.manuscript.reading"), value = 0.5,
                          read_manuscript(path))
    ms_files$manuscript <- path
    ms_files$name <- tools::file_path_sans_ext(name)
    ms_parts(parts)
    NULL
  }, error = identity)
  if (inherits(outcome, "error")) notify_user(outcome)
}

ms_load_template <- function(source, name) {
  ms_reset_result()
  ms_journal(NULL)
  ms_styles(character())
  ms_files$template <- NULL
  outcome <- tryCatch({
    path <- source()
    ms_journal(read_journal_template(path))
    ms_files$template <- path
    ms_files$template_name <- name
    NULL
  }, error = identity)
  if (inherits(outcome, "error")) notify_user(outcome)
}

observeEvent(input$ms_manuscript, ms_load_manuscript(
  function() save_uploaded_file(input$ms_manuscript, "docx"),
  input$ms_manuscript$name[[1L]]))
observeEvent(input$ms_template, ms_load_template(
  function() save_uploaded_file(input$ms_template, c("docx", "dotx", "dot")),
  input$ms_template$name[[1L]]))

# Files included in the package: original templates and an invented manuscript.
ms_load_frontiers <- function() ms_load_template(
  function() example_file_path("manuscript_frontiers.docx"),
  t("ui.static.ms_included_frontiers"))
observeEvent(input$ms_use_frontiers, ms_load_frontiers())
observeEvent(input$ms_use_submission, ms_load_template(
  function() example_file_path("manuscript_submission.docx"),
  t("ui.static.ms_included_submission")))
observeEvent(input$ms_use_article, ms_load_template(
  function() example_file_path("manuscript_article.docx"),
  t("ui.static.ms_included_article")))
# The example is ready to format; a template already chosen is kept.
# The repository and the online app include a real pair of files. The package on
# CRAN does not, so it uses the invented example.
observeEvent(input$ms_use_example, {
  own <- file.path(system.file("templates", package = "QuipuDocs"), "journal",
                   c("manuscript.docx", "template.docx"))
  if (all(file.exists(own))) {
    ms_load_manuscript(function() own[[1L]], "Diaz et al.docx")
    ms_load_template(function() own[[2L]], "Frontiers")
    updateCheckboxInput(session, "ms_declarations_last", value = TRUE)
    updateCheckboxInput(session, "ms_number_captions", value = TRUE)
    return()
  }
  ms_load_manuscript(function() example_file_path("manuscript_example.docx"),
                     "manuscript_example.docx")
  if (is.null(ms_files$template)) ms_load_frontiers()
})

# The file boxes only show uploads, so state here what is really in use.
output$ms_loaded_ui <- renderUI({
  S(!is.null(ms_files$manuscript) || !is.null(ms_files$template))
  tags$ul(class = "qp-ms-loaded",
    if (!is.null(ms_files$manuscript)) tags$li(tags$b(t("ui.manuscript.in_use_manuscript")),
      " ", ms_files$name, " ",
      downloadLink("ms_dl_manuscript", t("ui.manuscript.download_file"))),
    if (!is.null(ms_files$template)) tags$li(tags$b(t("ui.manuscript.in_use_template")),
      " ", ms_files$template_name, " ",
      downloadLink("ms_dl_template", t("ui.manuscript.download_file"))))
})
# The files in use can be saved, so the examples also serve as a starting point.
output$ms_dl_manuscript <- downloadHandler(
  filename = function() paste0(QuipuDocs:::sanitize_filename(ms_files$name), ".docx"),
  content = function(file) ms_copy_result(ms_files$manuscript, file))
output$ms_dl_template <- downloadHandler(
  filename = function() paste0(QuipuDocs:::sanitize_filename(
    tools::file_path_sans_ext(ms_files$template_name)), ".",
    tools::file_ext(ms_files$template)),
  content = function(file) ms_copy_result(ms_files$template, file))

observeEvent(list(input$ms_declarations_last, input$ms_objects_last,
                  input$ms_number_captions),
             ms_reset_result(), ignoreInit = TRUE)

# Style choices in a stable order; an empty choice has no names.
ms_sort_styles <- function(styles) {
  if (length(styles)) styles[order(names(styles))] else character()
}

# Parts review ------------------------------------------------------------
ms_visible <- reactive({
  parts <- ms_parts()
  req(parts)
  if (identical(input$ms_filter, "review")) which(parts$status != "sure")
  else seq_len(nrow(parts))
})

output$ms_table <- DT::renderDT({
  parts <- ms_parts()
  req(parts)
  rows <- ms_visible()
  labels <- names(ms_role_choices())[match(parts$role, ms_role_choices())]
  text <- parts$text
  long <- nchar(text) > 160L
  text[long] <- paste0(substr(text[long], 1L, 160L), "\u2026")
  text[!nzchar(text)] <- t("ui.manuscript.no_text")
  shown <- data.frame(parts$block, labels,
    vapply(parts$status, function(status)
      t(paste0("ui.manuscript.status.", status)), character(1)),
    text, stringsAsFactors = FALSE)[rows, , drop = FALSE]
  names(shown) <- c("#", t("ui.manuscript.part"), t("ui.manuscript.confidence"),
                    t("ui.manuscript.text"))
  DT::datatable(shown, rownames = FALSE, selection = "multiple",
    options = list(pageLength = 25, scrollY = "48vh", scrollCollapse = TRUE,
                   dom = "ftip", ordering = FALSE,
                   language = list(emptyTable = t("ui.manuscript.nothing_to_review"),
                                   search = t("ui.manuscript.search"))))
}, server = TRUE)

output$ms_review_ui <- renderUI({
  parts <- ms_parts()
  if (is.null(parts))
    return(div(class = "qp-data-empty", t("ui.manuscript.empty")))
  pending <- sum(parts$status != "sure")
  div(class = "qp-ms-review",
    p(class = "qp-ms-summary", role = "status",
      t("ui.manuscript.summary", nrow(parts), pending)),
    div(class = "qp-ms-assign",
      selectInput("ms_role", t("ui.manuscript.assign_label"),
                  choices = ms_role_choices(), selectize = FALSE, width = "240px"),
      actionButton("ms_assign", t("ui.manuscript.assign"),
                   class = "btn-primary btn-sm")),
    p(class = "text-muted small", t("ui.manuscript.assign_hint")))
})

observeEvent(input$ms_assign, {
  selected <- input$ms_table_rows_selected
  if (!length(selected)) return(notify_user(t("ui.manuscript.select_rows"), "warning"))
  if (!input$ms_role %in% QuipuDocs:::.manuscript_roles) return()
  parts <- ms_parts()
  rows <- ms_visible()[selected]
  rows <- rows[!is.na(rows)]
  parts$role[rows] <- input$ms_role
  parts$status[rows] <- "sure"
  parts$confidence[rows] <- 1
  ms_reset_result()
  ms_parts(parts)
})

# Journal styles ----------------------------------------------------------
output$ms_styles_ui <- renderUI({
  journal <- ms_journal()
  if (is.null(journal))
    return(div(class = "qp-data-empty", t("ui.manuscript.styles_empty")))
  chosen <- ms_styles()
  options <- attr(journal, "styles")
  roles <- setdiff(journal$role, "other")
  tagList(
    if (!isTRUE(attr(journal, "is_article")))
      div(class = "qp-data-error", role = "alert",
          t("ui.manuscript.not_a_template")),
    p(class = "text-muted small", t("ui.manuscript.styles_hint")),
    div(class = "qp-ms-styles", lapply(roles, function(role) {
      row <- match(role, journal$role)
      automatic <- t(paste0("ui.manuscript.origin.", journal$origin[[row]]),
                     journal$style[[row]])
      selectInput(paste0("ms_style_", role),
        t(paste0("ui.manuscript.role.", role)),
        choices = c(stats::setNames("", automatic), stats::setNames(options, options)),
        selected = if (role %in% names(chosen)) chosen[[role]] else "",
        selectize = FALSE, width = "100%")
    })))
})

observe({
  journal <- ms_journal()
  req(journal)
  current <- isolate(ms_styles())
  updated <- current
  for (role in setdiff(journal$role, "other")) {
    value <- input[[paste0("ms_style_", role)]]
    if (is.null(value)) next
    # Ignore a late value that belongs to the previous template.
    if (nzchar(value) && !value %in% attr(journal, "styles")) next
    if (nzchar(value)) updated[[role]] <- value
    else updated <- updated[names(updated) != role]
  }
  updated <- ms_sort_styles(updated)
  if (!identical(updated, current)) {
    ms_styles(updated)
    ms_reset_result()
  }
})

output$ms_dl_profile <- downloadHandler(
  filename = function() "quipu_journal_profile.json",
  content = function(file) {
    jsonlite::write_json(list(schema = "quipu_journal_profile", version = 1L,
      styles = as.list(ms_styles()),
      declarations_last = isTRUE(input$ms_declarations_last),
      objects_last = isTRUE(input$ms_objects_last),
      number_captions = isTRUE(input$ms_number_captions)),
      file, auto_unbox = TRUE, pretty = TRUE)
  })

observeEvent(input$ms_up_profile, {
  outcome <- tryCatch({
    journal <- ms_journal()
    if (is.null(journal)) QuipuDocs::abort_quipu("errors.manuscript_profile_template")
    path <- save_uploaded_file(input$ms_up_profile, "json")
    profile <- tryCatch(jsonlite::read_json(path), error = function(error) NULL)
    styles <- profile$styles
    if (!identical(profile$schema, "quipu_journal_profile") ||
        !is.list(styles) || !all(vapply(styles, function(value)
          is.character(value) && length(value) == 1L, logical(1))))
      QuipuDocs::abort_quipu("errors.manuscript_profile_invalid")
    styles <- vapply(styles, identity, character(1))
    if (any(!names(styles) %in% journal$role) ||
        any(!styles %in% attr(journal, "styles")))
      QuipuDocs::abort_quipu("errors.manuscript_profile_mismatch")
    for (role in setdiff(journal$role, "other"))
      updateSelectInput(session, paste0("ms_style_", role), selected =
        if (role %in% names(styles)) styles[[role]] else "")
    ms_styles(ms_sort_styles(styles))
    updateCheckboxInput(session, "ms_declarations_last",
                        value = isTRUE(profile$declarations_last))
    updateCheckboxInput(session, "ms_objects_last",
                        value = isTRUE(profile$objects_last))
    updateCheckboxInput(session, "ms_number_captions",
                        value = isTRUE(profile$number_captions))
    ms_reset_result()
    NULL
  }, error = identity)
  if (inherits(outcome, "error")) notify_user(outcome)
})

# Formatting and preview --------------------------------------------------
observeEvent(input$ms_format, {
  if (is.null(ms_files$manuscript) || is.null(ms_files$template) ||
      is.null(ms_parts()))
    return(notify_user(t("ui.manuscript.need_files"), "warning"))
  ms_reset_result()
  folder <- register_temporary_file(tempfile("quipu_manuscript_result_"))
  dir.create(folder)
  output_file <- file.path(folder, "manuscript.docx")
  styles <- ms_styles()
  outcome <- withProgress(message = t("ui.manuscript.formatting"), value = 0.3, {
    formatted <- tryCatch(format_manuscript(
      ms_files$manuscript, ms_files$template, output_file, parts = ms_parts(),
      styles = if (length(styles)) styles else NULL,
      declarations_last = isTRUE(input$ms_declarations_last),
      objects_last = isTRUE(input$ms_objects_last),
      number_captions = isTRUE(input$ms_number_captions)), error = identity)
    if (!inherits(formatted, "error") && nzchar(pdf_engine())) {
      incProgress(0.4, detail = t("ui.manuscript.creating_preview"))
      # The PDF is only the preview. It is made from an adjusted copy; the
      # Word result is not touched.
      pdf_folder <- file.path(folder, "pdf")
      dir.create(pdf_folder)
      pdf_source <- file.path(pdf_folder, "manuscript.docx")
      converted <- tryCatch({
        file.copy(output_file, pdf_source)
        QuipuDocs:::.prepare_docx_pdf_shapes(pdf_source)
        QuipuDocs:::.convert_docx_with_dxpdf(pdf_source, pdf_folder,
          timeout_seconds = max(90, getOption("quipu.dxpdf_timeout", 15)))
      },
        error = function(error) list(outputs = character(),
                                     log = conditionMessage(error)))
      if (length(converted$log))
        message("Quipu manuscript PDF: ", converted$log[[1L]])
      if (length(converted$outputs) == 1L) formatted$pdf <- converted$outputs[[1L]]
    }
    if (!inherits(formatted, "error") && is.null(formatted$pdf)) {
      incProgress(0.2, detail = t("ui.manuscript.creating_preview"))
      # The formatted file is valid even if this view cannot be built.
      formatted$html <- tryCatch(QuipuDocs:::.ms_preview_html(output_file,
        file.path(folder, "preview.html"), labels = c(
          picture = t("ui.manuscript.preview_picture"),
          note = t("ui.manuscript.preview_note"),
          print = "")),
        error = function(error) {
          message("Quipu manuscript preview: ", conditionMessage(error))
          NULL
        })
    }
    formatted
  })
  if (inherits(outcome, "error")) {
    ms_error(outcome)
    return()
  }
  ms_preview$pdf <- outcome$pdf
  ms_preview$revision <- ms_preview$revision + 1L
  ms_result(outcome)
  updateTabsetPanel(session, "ms_tabs", selected = "preview")
})

ms_notice_text <- function(key, detail) {
  if (key %in% c("messages.manuscript_missing_parts",
                 "messages.manuscript_missing_statements")) {
    prefix <- if (identical(key, "messages.manuscript_missing_parts"))
      "ui.manuscript.role." else "ui.manuscript.statement."
    items <- strsplit(detail, ",", fixed = TRUE)[[1L]]
    detail <- paste(vapply(items, function(item) t(paste0(prefix, item)),
                           character(1)), collapse = ", ")
  }
  if (nzchar(detail)) t(key, detail) else t(key)
}

output$ms_result_ui <- renderUI({
  error <- ms_error()
  if (!is.null(error))
    return(div(class = "qp-data-error", role = "alert", localize_error(error)))
  result <- ms_result()
  if (is.null(result)) return(NULL)
  counts <- as.list(result$counts)
  tagList(
    div(class = "qp-export-feedback is-success", role = "status",
      div(class = "qp-export-feedback-line", quipu_icon("circle-check"),
        tags$span(t("ui.manuscript.verified", counts$text, counts$tables,
                    counts$pictures, counts$equations)))),
    div(class = "qp-ms-downloads",
      downloadButton("ms_dl_docx", t("ui.manuscript.download_word"),
                     class = "btn-primary btn-sm")),
    if (nrow(result$notices)) div(class = "qp-ms-notices",
      tags$strong(t("ui.manuscript.check_before")),
      tags$ul(lapply(seq_len(nrow(result$notices)), function(i)
        tags$li(ms_notice_text(result$notices$key[[i]],
                               result$notices$detail[[i]]))))))
})

output$ms_preview_ui <- renderUI({
  result <- ms_result()
  if (is.null(result) || is.null(c(result$pdf, result$html)))
    return(div(class = "qp-data-empty", t(if (is.null(result))
      "ui.manuscript.preview_empty" else "ui.manuscript.preview_failed")))
  # This view travels inside the page: hosted versions without a server cannot
  # open it from an address. Its isolated frame cannot reach the application.
  if (is.null(result$pdf))
    return(tags$iframe(class = "qp-ms-preview", sandbox = "allow-scripts allow-modals",
      title = t("ui.manuscript.preview_title"),
      srcdoc = QuipuDocs:::.ms_read_text(result$html)))
  separator <- if (grepl("?", ms_preview_url, fixed = TRUE)) "&" else "?"
  tags$iframe(class = "qp-ms-preview", title = t("ui.manuscript.preview_title"),
    src = paste0(ms_preview_url, separator, "rev=", ms_preview$revision))
})

ms_download_name <- function(extension) {
  name <- QuipuDocs:::sanitize_filename(ms_files$name)
  paste0(name, "_journal.", extension)
}
ms_copy_result <- function(source, file) {
  if (is.null(source) || !file.exists(source) ||
      !isTRUE(file.copy(source, file, overwrite = TRUE)))
    QuipuDocs::abort_quipu("errors.manuscript_format_failed")
}
output$ms_dl_docx <- downloadHandler(
  filename = function() ms_download_name("docx"),
  content = function(file) ms_copy_result(ms_result()$output, file))
