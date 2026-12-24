# Quipu application UI and static translation bindings.

source(file.path(system.file("app", package = "QuipuDocs"),
                 "modules", "ui_components.R"), local = TRUE)

# Tag static labels with stable localization keys without changing Shiny IDs.
.ui_static_translation_map <- local({
  catalog_path <- system.file("app", "i18n", "en.json", package = "QuipuDocs")
  if (!nzchar(catalog_path)) {
    catalog_path <- file.path("inst", "app", "i18n", "en.json")
  }
  if (!file.exists(catalog_path)) {
    stop("Quipu English translation catalogue is missing.", call. = FALSE)
  }
  catalog <- jsonlite::fromJSON(catalog_path)
  entries <- catalog[startsWith(names(catalog), "ui.static.")]
  stats::setNames(names(entries), unlist(entries, use.names = FALSE))
})

# Return NULL for visible text without a translation key.
.ui_static_key <- function(text) {
  if (!(text %in% names(.ui_static_translation_map))) return(NULL)
  unname(.ui_static_translation_map[[text]])
}

.localize_static_ui <- function(node) {
  if (inherits(node, "shiny.tag")) {
    if (!is.null(node$name) && node$name %in% c("script", "style")) return(node)
    for (attribute in c("title", "aria-label", "placeholder")) {
      value <- node$attribs[[attribute]]
      if (is.character(value) && length(value) == 1L && !is.na(value)) {
        key <- .ui_static_key(value)
        if (!is.null(key)) {
          node$attribs[[paste0("data-quipu-i18n-", attribute)]] <- key
        }
      }
    }
    for (index in seq_along(node$children)) {
      child <- node$children[[index]]
      if (is.null(child)) next
      if (is.character(child) && length(child) == 1L && !is.na(child)) {
        key <- .ui_static_key(child)
        if (!is.null(key)) {
          if (!is.null(node$name) &&
              node$name %in% c("option", "textarea", "title")) {
            node$attribs[["data-quipu-i18n"]] <- key
          } else if (length(node$children) == 1L) {
            node$attribs[["data-quipu-i18n"]] <- key
          } else {
            node$children[[index]] <- shiny::tags$span(
              `data-quipu-i18n` = key, child)
          }
        }
      } else {
        node$children[[index]] <- .localize_static_ui(child)
      }
    }
    return(node)
  }
  if (is.null(node)) return(NULL)
  if (is.list(node)) {
    # Recent Shiny versions keep the text of a button inside a nested list.
    result <- lapply(node, function(child) {
      if (is.character(child) && !inherits(child, "html") &&
          length(child) == 1L && !is.na(child)) {
        key <- .ui_static_key(child)
        if (!is.null(key))
          return(shiny::tags$span(`data-quipu-i18n` = key, child))
      }
      .localize_static_ui(child)
    })
    attributes(result) <- attributes(node)
    return(result)
  }
  node
}

ui <- .localize_static_ui(bslib::page_navbar(
  title = tags$span(class = "marca", tags$img(src = "quipu.png", height = 29, class = "me-2 qp-logo", alt = ""), "QUIPU"),
  id = "nav", theme = quipu_theme, fillable = FALSE, window_title = "Quipu",
  header = tags$head(
    tags$link(rel = "icon", type = "image/png", href = "quipu.png"),
    tags$meta(name = "theme-color", content = "#286A8A"),
    tags$link(rel = "stylesheet", href = quipu_asset("quipu.css")),
                     tags$script(src = quipu_asset("quipu.js")),
                     tags$script(src = quipu_asset("quipu-language.js")),
                     tags$script(src = quipu_asset("quipu-selectors.js")),
                     tags$script(src = "quipu-ui-i18n.js"),
                     tags$script(src = quipu_asset("quipu-pdf.js")),
                     tags$script(src = "quipu-studio-state.js"),
                     tags$script(src = "quipu-studio-sync.js"),
                     tags$script(src = "quipu-studio-history.js"),
                     tags$script(src = quipu_asset("quipu-studio.js")),
                     tags$script(src = "quipu-data.js"),
                     if (isTRUE(getOption("quipu.hosted", FALSE)))
                       tags$script(src = quipu_asset("quipu-download.js")),
                     tags$script(src = "quipu-templates.js")),

  # Keep the main workspaces next to the Quipu brand.
  # Keep existing input IDs to preserve server and browser event bindings.
  bslib::nav_panel(tagList(quipu_icon("database"), tags$span("Data")), value = "data",
    div(class = "qp-data-page qp-data-page",
      bslib::layout_columns(col_widths = c(3, 9),
        bslib::card(class = "qp-data-import qp-data-import",
          quipu_card_title("database", "Data source"),
          p(class = "qp-data-caption", "Choose a source, then load its records."),
          div(class = "qp-data-sources qp-data-source-picker",
            radioButtons("origen", "Source", c("Excel / CSV" = "archivo",
              "Google Sheets" = "google", "Paste" = "pegar", "Manual" = "manual"),
              inline = TRUE)),
          div(class = "qp-data-source-fields",
            conditionalPanel("input.origen == 'archivo'",
              div(class = "qp-data-upload", id = "qp_data_upload",
                div(class = "qp-data-field-heading",
                  quipu_icon("file-spreadsheet"),
                  tags$span("Excel / CSV / TSV")),
                fileInput("archivo", NULL, accept = c(".xlsx", ".xls", ".csv", ".tsv"),
                  buttonLabel = "Choose file", placeholder = ""),
                div(class = "qp-data-upload-status", id = "qp_archivo_status",
                  role = "status", `aria-live` = "polite", hidden = "hidden"))),
            conditionalPanel("input.origen == 'google'",
              div(class = "qp-data-google-card",
                div(class = "qp-data-field-heading",
                  quipu_icon("link"), tags$span("Google Sheets")),
                textInput("url", "Google Sheets URL",
                  placeholder = "https://docs.google.com/spreadsheets/d/..."),
                uiOutput("google_login_ui"),
                tags$small(class = "qp-data-google-note",
                  title = "Public HTTPS images and shared Google Drive files are supported. Native cell images and IMAGE() formulas require the Google Apps Script bridge.",
                  quipu_icon("info"),
                  " Images: HTTPS URLs, shared Drive files or connected Sheets cell images."))),
            conditionalPanel("input.origen == 'pegar'",
              div(class = "qp-data-paste-card",
                div(class = "qp-data-field-heading",
                  quipu_icon("clipboard-paste"), tags$span("Paste data")),
                textAreaInput("pegado", "Paste cells with column headings", rows = 5))),
            conditionalPanel("input.origen == 'archivo' || input.origen == 'google'",
              div(class = "qp-data-sheet-input",
                uiOutput("hojas_selector_ui"))),
            conditionalPanel("input.origen == 'manual'",
              div(class = "qp-data-manual-card",
                div(class = "qp-data-field-heading",
                  quipu_icon("table-2"), tags$span("Manual table")),
                textInput("man_cols", "Columns (separated by commas)", value = "name, position"),
                div(class = "qp-data-manual-actions",
                  primary_action_button("man_crear", "Create table"),
                  primary_action_button("man_campos", "Use template fields"),
                  primary_action_button("man_fila_add", "+ Add row"),
                  actionButton("man_fila_del", "Remove rows", class = "btn-outline-danger btn-sm")),
                tags$small(class = "qp-data-help", "Double-click a cell to edit.")))),
          div(class = "qp-data-load-actions qp-data-load-actions",
            actionButton("cargar", textOutput("txt_cargar", inline = TRUE),
              class = "btn-primary", width = "100%"),
            uiOutput("datos_error")),
          tags$details(class = "qp-data-examples",
            tags$summary(quipu_icon("flask-conical"), " Try example data"),
            div(class = "qp-data-example-buttons",
              primary_action_button("ej_oficios", "Word example"),
              primary_action_button("ej_certs", "Certificate example")))
        ),
        bslib::card(class = "qp-data-preview qp-data-preview",
          quipu_card_title("table-2", "Data preview"),
          div(class = "qp-data-summary-row",
            uiOutput("msg_datos"),
            uiOutput("continuar_datos")),
          div(class = "qp-data-table-area", 
            conditionalPanel("input.origen == 'manual'", DT::DTOutput("tabla_manual")),
            conditionalPanel("input.origen != 'manual'", DT::DTOutput("tabla")))
        )
      )
    )
  ),

  # Document workspace
  bslib::nav_panel(tagList(icon("pen-ruler"), tags$span("Template & generate")), value = "template",
    div(class = "qp-template-workspace",
      # Shared document-mode header. Keep the original Shiny input id `tipo`.
      div(class = "qp-workspace-header",
        div(class = "qp-workspace-brand", icon("layer-group"), "Quipu Studio"),
        div(class = "qp-workspace-type-switch",
          radioButtons("tipo", NULL, c("Word" = "word", "Certificate" = "imagen"), inline = TRUE)),
        conditionalPanel("input.tipo == 'word'",
          div(class = "qp-word-quick-actions",
            div(class = "qp-word-preview-controls",
              tags$label(`for` = "fila_prev_word", class = "qp-word-row-label", "Row"),
              numericInput("fila_prev_word", NULL, 1, min = 1, width = "52px"),
              div(class = "qp-word-row-count", textOutput("pie_vista_word"))),
            tags$button(type = "button", id = "qp_word_fields_jump",
              class = "btn btn-outline-primary btn-sm", icon("list"), " Fields"),
            tags$button(type = "button", id = "qp_word_export_jump",
              class = "btn btn-primary btn-sm", `aria-expanded` = "false",
              `aria-controls` = "qp_studio_export_card", icon("download"), " Export"))),
        conditionalPanel("input.tipo == 'imagen'",
          div(class = "qp-studio-toolbar",
            div(class = "qp-studio-tools",
              primary_action_button("el_add", tagList(icon("font"), " Text")),
              primary_action_button("el_add_image", tagList(icon("image"), " Image")),
              primary_action_button("el_add_qr", tagList(icon("qrcode"), " QR")),
              actionButton("el_duplicate", tagList(icon("clone"), " Duplicate"), class = "btn-outline-secondary btn-sm"),
              actionButton("el_del", tagList(icon("trash"), " Delete"), class = "btn-outline-danger btn-sm"),
              tags$button(type = "button", id = "studio_undo", disabled = "disabled",
                class = "btn btn-outline-secondary btn-sm", icon("rotate-left"), " Undo"),
              tags$button(type = "button", id = "studio_redo", disabled = "disabled",
                class = "btn btn-outline-secondary btn-sm", icon("rotate-right"), " Redo")),
            div(class = "qp-studio-toolbar-right",
              radioButtons("studio_mode", NULL, c("Edit" = "edit", "Preview" = "preview"),
                inline = TRUE, selected = "edit"),
              tags$span(id = "studio_save_status", class = "qp-studio-save-status",
                hidden = "hidden", role = "status", `aria-live` = "polite"),
              tags$button(type = "button", id = "studio_retry", hidden = "hidden",
                class = "btn btn-outline-warning btn-sm", " Retry save"),
              downloadButton("dl_diseno", "Save design", class = "btn-outline-primary btn-sm"),
              tags$button(type = "button", id = "studio_export_toggle",
                class = "btn btn-primary btn-sm", `aria-expanded` = "false",
                `aria-controls` = "qp_studio_export_card",
                icon("download"), " Export"))
          )
        )
      ),

      # Word retains its established workflow and field IDs; only the layout
      # changes. The Word template remains the authority for page formatting.
      conditionalPanel("input.tipo == 'word'",
        div(class = "qp-word-workspace",
          div(class = "qp-word-sidebar",
            div(class = "qp-word-sidebar-tabs", role = "tablist", `aria-label` = "Word tools",
              tags$button(type = "button", class = "qp-word-tab is-active", `data-word-tab` = "template", `aria-selected` = "true", "Template"),
              tags$button(type = "button", class = "qp-word-tab", `data-word-tab` = "fields", `aria-selected` = "false", "Fields"),
              tags$button(type = "button", class = "qp-word-tab", `data-word-tab` = "settings", `aria-selected` = "false", "Settings")),
            div(class = "qp-word-side-body",
            div(class = "qp-word-pane is-active", `data-word-pane` = "template",
              bslib::card(class = "qp-word-template-card", card_title("file-lines", "Word template"),
              div(class = "qp-template-upload qp-word-upload", id = "qp_word_upload",
                fileInput("up_docx", NULL, accept = ".docx",
                  buttonLabel = "Choose Word file", placeholder = ""),
                tags$span(class = "qp-upload-status", id = "qp_word_upload_status",
                  role = "status", `aria-live` = "polite", hidden = "hidden")),
              primary_action_button("usar_oficio", "Use the example letter")
            )),
            div(class = "qp-word-pane", `data-word-pane` = "fields",
            bslib::card(id = "qp_word_fields", class = "qp-word-fields-card",
              card_title("sliders", "Fields & data sources"),
              p(class = "qp-word-section-note",
                "Link fields to table columns or enter a value. The Word template controls the layout."),
              div(class = "qp-word-fields-list", uiOutput("mapeo"))
            )),
            div(class = "qp-word-pane", `data-word-pane` = "settings",
              bslib::card(class = "qp-word-settings-card", card_title("sliders", "Word settings"),
              uiOutput("word_qr_options"),
              div(class = "qp-pdf-settings qp-dxpdf-settings",
                h6("PDF conversion engine · dxpdf"),
                p(class = "qp-word-section-note",
                  "Word PDF preview and export use dxpdf. If it is missing, use Set up Python + dxpdf to prepare an isolated environment."),
                p(class = "small", textOutput("qp_pdf_engine_status")),
                div(class = "d-flex gap-2 flex-wrap",
                  actionButton("qp_pdf_check", "Detect dxpdf", class = "btn-outline-secondary btn-sm"),
                  actionButton("qp_pdf_setup", "Set up Python + dxpdf", class = "btn-primary btn-sm"),
                  actionButton("qp_pdf_test", "Test dxpdf", class = "btn-outline-secondary btn-sm")),
                p(class = "small", textOutput("qp_pdf_test_status"))
              ),
              bslib::accordion(open = FALSE, id = "acc_campos",
                bslib::accordion_panel("Edit the Word fields (rename, remove, add)",
                  h6("Rename or remove a field"),
                  selectInput("ed_campo", "Field", choices = NULL),
                  textInput("ed_nuevo", "New name", placeholder = "e.g. place"),
                  div(class = "d-flex gap-2 mb-2",
                    actionButton("ed_renombrar", "Rename", class = "btn-primary btn-sm"),
                    actionButton("ed_quitar", "Remove from Word", class = "btn-outline-danger btn-sm")),
                  hr(), h6("Add a field"),
                  selectizeInput("ag_texto", "Text in the Word file", choices = NULL,
                    options = list(create = TRUE, placeholder = "Choose or type the exact text")),
                  textInput("ag_campo", "Name of the new field", placeholder = "e.g. city"),
                  actionButton("ag_agregar", "Turn into a field", class = "btn-primary btn-sm"),
                  hr(), div(class = "d-flex gap-2 flex-wrap",
                    actionButton("ed_restaurar", "Back to the original Word", class = "btn-outline-secondary btn-sm"),
                    downloadButton("dl_plantilla", "Save edited Word", class = "btn-outline-primary btn-sm"))
                )
              ),
              div(class = "qp-word-settings-actions",
                downloadButton("dl_config", "Save settings", class = "btn-outline-primary btn-sm"),
                fileInput("up_config", NULL, accept = ".json", buttonLabel = "Load settings", placeholder = ""))
            ))
            )
          ),
          tags$div(id = "qp_word_sidebar_splitter", class = "qp-word-sidebar-splitter", role = "separator",
            tabindex = "0", `aria-label` = "Resize Word tools panel", `aria-orientation` = "vertical"),
          div(class = "qp-word-preview",
            bslib::card(class = "qp-word-preview-card",
              div(class = "qp-word-preview-stage", uiOutput("vista_ui"))
            )
          )
        )
      ),

      # Certificate workspace: fixed tools, scrolling left inspector, wide canvas.
      conditionalPanel("input.tipo == 'imagen'",
        div(class = "qp-studio",
          div(class = "qp-certificate-commandrow",
            div(class = "qp-studio-formatbar", id = "studio_formatbar", role = "toolbar",
              `aria-label` = "Selected text formatting",
            tags$span(class = "qp-studio-format-label", icon("font"), " Text"),
            tags$label(class = "qp-studio-sr-only", `for` = "studio_font_family", "Font family"),
            tags$select(id = "studio_font_family", class = "qp-studio-format-font form-select form-select-sm",
              tags$option(value = "serif", "Serif"),
              tags$option(value = "sans", "Sans"),
              tags$option(value = "mono", "Monospace"),
              tags$option(value = "Arial", "Arial"),
              tags$option(value = "Calibri", "Calibri"),
              tags$option(value = "Georgia", "Georgia"),
              tags$option(value = "Times New Roman", "Times New Roman"),
              tags$option(value = "Verdana", "Verdana"),
              tags$option(value = "DejaVu Sans", "DejaVu Sans")),
            tags$label(class = "qp-studio-sr-only", `for` = "studio_font_size", "Text size"),
            tags$input(id = "studio_font_size", type = "number", min = "6", max = "400",
              step = "1", value = "24", class = "form-control form-control-sm qp-studio-format-size",
              title = "Text size (relative to certificate width)"),
            tags$span(class = "qp-studio-format-separator"),
            tags$button(type = "button", class = "qp-studio-format-btn", id = "studio_font_bold",
              `data-studio-format` = "bold", title = "Bold", `aria-label` = "Bold",
              `aria-pressed` = "false", tags$b("B")),
            tags$button(type = "button", class = "qp-studio-format-btn", id = "studio_font_italic",
              `data-studio-format` = "italic", title = "Italic", `aria-label` = "Italic",
              `aria-pressed` = "false", tags$i("I")),
            tags$span(class = "qp-studio-format-separator"),
            tags$button(type = "button", class = "qp-studio-format-btn", id = "studio_font_left",
              `data-studio-format` = "alignment", `data-value` = "left",
              title = "Align left", `aria-label` = "Align left", `aria-pressed` = "false", icon("align-left")),
            tags$button(type = "button", class = "qp-studio-format-btn", id = "studio_font_center",
              `data-studio-format` = "alignment", `data-value` = "center",
              title = "Align center", `aria-label` = "Align center", `aria-pressed` = "false", icon("align-center")),
            tags$button(type = "button", class = "qp-studio-format-btn", id = "studio_font_right",
              `data-studio-format` = "alignment", `data-value` = "right",
              title = "Align right", `aria-label` = "Align right", `aria-pressed` = "false", icon("align-right")),
            tags$button(type = "button", class = "qp-studio-format-btn", id = "studio_font_justify",
              `data-studio-format` = "alignment", `data-value` = "justify",
              title = "Justify text", `aria-label` = "Justify text", `aria-pressed` = "false", icon("align-justify")),
            tags$span(class = "qp-studio-format-separator"),
            tags$label(class = "qp-studio-format-color-label", `for` = "studio_font_color", "Color"),
            tags$input(type = "color", id = "studio_font_color", value = "#000000",
              title = "Text color", `aria-label` = "Text color"),
            tags$span(id = "studio_format_hint", class = "qp-studio-format-hint")),
            div(class = "qp-studio-canvas-head",
              div(class = "qp-studio-row-control",
                tags$label(`for` = "fila_prev", "Row"),
                numericInput("fila_prev", NULL, 1, min = 1, width = "74px"),
                textOutput("pie_vista", inline = TRUE)),
              div(class = "qp-studio-zoom",
                tags$button(type = "button", id = "studio_zoom_out", class = "btn btn-outline-secondary btn-sm", "−"),
                tags$span(id = "studio_zoom_label", "Fit"),
                tags$button(type = "button", id = "studio_zoom_in", class = "btn btn-outline-secondary btn-sm", "+"),
                tags$button(type = "button", id = "studio_zoom_fit", class = "btn btn-outline-secondary btn-sm", "Fit"),
                tags$button(type = "button", id = "studio_zoom_100", class = "btn btn-outline-secondary btn-sm",
                  title = "100% of fitted size", "100%"))
            )),
          div(class = "qp-studio-grid",
            div(class = "qp-studio-sidebar", id = "studio_sidebar",
              div(class = "qp-studio-sidebar-tabs", role = "tablist",
                `aria-label` = "Certificate editor panels",
                tags$button(type = "button", class = "qp-studio-tab is-active",
                  role = "tab", `aria-selected` = "true", `data-studio-tab` = "data", "Data"),
                tags$button(type = "button", class = "qp-studio-tab",
                  role = "tab", `aria-selected` = "false", `data-studio-tab` = "objects", "Objects"),
                tags$button(type = "button", class = "qp-studio-tab",
                  role = "tab", `aria-selected` = "false", `data-studio-tab` = "properties", "Properties")
              ),
              div(class = "qp-studio-sidebar-body",
                div(class = "qp-studio-pane", `data-studio-pane` = "objects", role = "tabpanel",
                  div(class = "qp-studio-section",
                    h5(icon("layer-group"), " Objects"),
                    radioButtons("el_sel", NULL, choices = c("(no elements yet)" = ""))
                  )
                ),
                div(class = "qp-studio-pane", `data-studio-pane` = "properties", role = "tabpanel",
                  div(class = "qp-studio-section",
                    h5(icon("sliders"), " Properties"),
                    conditionalPanel("input.el_sel == ''",
                      p(class = "text-muted", "Select an object to edit its content, source and appearance.")),
                    conditionalPanel("input.el_sel != ''",
                      radioButtons("el_tipo", "Object type", c("Text" = "text", "QR code" = "qr",
                        "Image" = "image"), inline = TRUE),
                      textAreaInput("el_texto", "Content or {{field}}", rows = 2),
                      conditionalPanel("input.el_tipo == 'text'",
                        div(class = "qp-studio-field-actions",
                          selectizeInput("el_campo", "Insert field", choices = NULL,
                            options = list(create = TRUE), width = "100%"),
                          tags$button(type = "button", id = "studio_insert_field",
                            class = "btn btn-outline-primary btn-sm",
                            icon("plus"), " Insert"),
                          tags$span(class = "qp-studio-sr-only", "Insert a field at the text cursor."))),
                      uiOutput("studio_source_select"),
                      tags$details(class = "qp-studio-details",
                        tags$summary("Advanced"),
                        div(class = "qp-studio-two",
                          sliderInput("el_x", "Horizontal (%)", 0, 100, 50, step = 0.5),
                          sliderInput("el_y", "Vertical (%)", 0, 100, 50, step = 0.5)),
                        conditionalPanel("input.el_tipo == 'text'",
                          sliderInput("el_ancho", "Text box width (%) · 0 = auto", 0, 100, 0, step = 0.5),
                          sliderInput("el_alto_texto", "Text box height (%) · 0 = auto", 0, 100, 0, step = 0.5)),
                        conditionalPanel("input.el_tipo == 'image'",
                          div(class = "qp-studio-two",
                            sliderInput("el_image_width", "Width (%)", 1, 100, 20, step = 1),
                            sliderInput("el_image_height", "Height (%)", 1, 100, 25, step = 1)))),
                      conditionalPanel("input.el_tipo == 'qr'",
                        sliderInput("el_tam", "QR size", 6, 400, 110, step = 1)),
                      conditionalPanel("input.el_tipo == 'qr'",
                        radioButtons("el_qr_fondo", "Background", c("White" = "white",
                          "Transparent" = "transparent"), inline = TRUE)),
                      conditionalPanel("input.el_tipo == 'image'",
                        radioButtons("el_image_fit", "Image framing", c("Fit" = "fit",
                          "Fill" = "fill"), inline = TRUE)),
                      conditionalPanel("input.el_tipo == 'qr'",
                        div(class = "qp-studio-color-row", tags$label(`for` = "el_color", "Color"),
                          tags$input(type = "color", id = "el_color", value = "#000000",
                            class = "form-control form-control-color")))
                    )
                  )
                ),
                div(class = "qp-studio-pane is-active", `data-studio-pane` = "data", role = "tabpanel",
                  div(class = "qp-studio-section",
                    h5(icon("file-image"), " Background"),
                    div(class = "qp-template-upload qp-certificate-upload", id = "qp_cert_upload",
                      fileInput("up_img", NULL, accept = c(".png", ".jpg", ".jpeg"),
                        buttonLabel = "Choose background", placeholder = ""),
                      tags$span(class = "qp-upload-status", id = "qp_cert_upload_status",
                        role = "status", `aria-live` = "polite", hidden = "hidden")),
                    primary_action_button("usar_cert", "Example certificate")
                  ),
                  div(class = "qp-studio-section",
                    h5(icon("database"), " Data connections"),
                    uiOutput("studio_mapeo")
                  ),
                  div(class = "qp-studio-section",
                    tags$details(class = "qp-studio-details",
                      tags$summary("Save or load layout"),
                      fileInput("up_diseno", "Design JSON", accept = ".json",
                        buttonLabel = "Load design", placeholder = ""),
                      downloadButton("studio_dl_config", "Save all settings", class = "btn-outline-primary btn-sm"),
                      fileInput("studio_up_config", "Settings JSON", accept = ".json",
                        buttonLabel = "Load settings", placeholder = ""))
                  )
                )
              )
            ),
            tags$div(id = "studio_sidebar_splitter", class = "qp-studio-sidebar-splitter",
              role = "separator", tabindex = "0", `aria-orientation` = "vertical",
              `aria-label` = "Resize the inspector panel"),
            div(class = "qp-studio-main",
              div(class = "qp-studio-viewport",
                div(id = "studio_canvas_shell", class = "qp-studio-canvas-shell",
                  div(id = "studio_canvas", class = "qp-studio-canvas", role = "application",
                    `aria-label` = "Interactive certificate canvas")),
                div(id = "studio_exact_preview", class = "qp-studio-exact-preview",
                  imageOutput("vista", height = "auto"))),
              div(class = "qp-studio-hint qp-studio-sr-only", id = "studio_hint",
                "Click an object to edit it. The preview uses the export engine.")
            )
          )
        )
      ),
      # Shared export panel for Word and certificate workflows.
      bslib::card(id = "qp_studio_export_card", class = "qp-studio-export qp-export-v8",
                quipu_card_title("download", "Export documents"),
                tags$button(type = "button", id = "studio_export_close",
                  class = "qp-studio-export-close btn btn-outline-secondary btn-sm",
                  `aria-label` = "Close export panel", "×"),
                uiOutput("qp_export_mode_info"),
                checkboxGroupInput("formatos", "Output formats",
                  c("Word (.docx)" = "docx", "PDF (.pdf)" = "pdf"), selected = "docx"),
                conditionalPanel("input.tipo == 'imagen'",
                  div(class = "qp-export-dpi",
                    numericInput("certificado_dpi", "Resolution (DPI)", value = 300,
                      min = 72, max = 1200, step = 1, width = "170px"))),
                textInput("nombre_zip", "ZIP file name", value = "", placeholder = "Document name"),
                textInput("nombre_archivos", "File name for each document", value = "",
                  placeholder = "Automatic, e.g. {{n}}_{{name}}"),
                selectInput("carpeta_por", "Split into folders by",
                  choices = c("No folders (all together)" = ""), selected = ""),
                uiOutput("qp_filename_example"),
                checkboxInput("prueba", "Test mode: first row only", FALSE),
                uiOutput("resumen_gen"),
                actionButton("generar", tagList(quipu_icon("download"), " Generate documents"),
                  class = "btn-primary qp-export-generate"),
                div(class = "qp-export-result", `aria-live` = "polite",
                  uiOutput("qp_export_result"),
                  conditionalPanel("output.qp_zip_ready",
                    div(class = "qp-export-download",
                      downloadButton("dl_zip", "Download ZIP", class = "btn-outline-primary")))),
                # Keep the existing download handler without duplicating export actions.
                div(style = "display:none", `aria-hidden` = "true",
                  downloadButton("dl_uno", "Only the one in the preview"))
              )
    )
  ),

  # Manuscript workspace: author's Word file plus a journal template.
  bslib::nav_panel(tagList(quipu_icon("book-open"), tags$span("Manuscript")), value = "manuscript",
    div(class = "qp-ms-page",
      bslib::layout_columns(col_widths = c(4, 8),
        bslib::card(class = "qp-ms-inputs",
          quipu_card_title("book-open", "Format for a journal"),
          p(class = "qp-data-caption",
            "Upload your manuscript and the journal's Word template. Only the format changes, never your text."),
          fileInput("ms_manuscript", "1. Your manuscript (.docx)", accept = ".docx",
            width = "100%", buttonLabel = "Choose manuscript", placeholder = ""),
          fileInput("ms_template", "2. Journal template (.docx, .dotx, .dot)",
            accept = c(".docx", ".dotx", ".dot"),
            width = "100%", buttonLabel = "Choose template", placeholder = ""),
          div(class = "qp-ms-included",
            p(class = "text-muted small", "Or start with a template included in Quipu:"),
            actionButton("ms_use_frontiers", "Similar to Frontiers",
              class = "btn-outline-primary btn-sm"),
            actionButton("ms_use_submission", "Double-spaced, numbered lines",
              class = "btn-outline-primary btn-sm"),
            actionButton("ms_use_article", "Article style",
              class = "btn-outline-primary btn-sm"),
            actionButton("ms_use_example", "Try an example manuscript",
              class = "btn-outline-secondary btn-sm")),
          uiOutput("ms_loaded_ui"),
          tags$details(class = "qp-ms-journals",
            tags$summary("Find a journal template"),
            p(class = "text-muted small",
              "These links open the official file of each publisher. Download it and choose it above."),
            tags$ul({
              journals <- c(
                "Agronom\u00eda Mesoamericana" = "https://revistas.ucr.ac.cr/index.php/ragromeso/libraryFiles/downloadPublic/4",
                "Agricultural & Environmental Letters (ACSESS)" = "https://sciencesocieties.org/files/publications/journal-template-ael.docx",
                "Frontiers (.zip)" = "https://www.frontiersin.org/Design/zip/Frontiers_Word_Templates.zip",
                "Agronomy (MDPI)" = "https://www.mdpi.com/files/word-templates/agronomy-template.dot",
                "Agriculture (MDPI)" = "https://www.mdpi.com/files/word-templates/agriculture-template.dot",
                "Applied Sciences (MDPI)" = "https://www.mdpi.com/files/word-templates/applsci-template.dot",
                "Foods (MDPI)" = "https://www.mdpi.com/files/word-templates/foods-template.dot",
                "Horticulturae (MDPI)" = "https://www.mdpi.com/files/word-templates/horticulturae-template.dot",
                "Plants (MDPI)" = "https://www.mdpi.com/files/word-templates/plants-template.dot",
                "Remote Sensing (MDPI)" = "https://www.mdpi.com/files/word-templates/remotesensing-template.dot",
                "Sensors (MDPI)" = "https://www.mdpi.com/files/word-templates/sensors-template.dot",
                "Soil Systems (MDPI)" = "https://www.mdpi.com/files/word-templates/soilsystems-template.dot",
                "Sustainability (MDPI)" = "https://www.mdpi.com/files/word-templates/sustainability-template.dot",
                "Water (MDPI)" = "https://www.mdpi.com/files/word-templates/water-template.dot")
              lapply(names(journals), function(name) tags$li(tags$a(
                href = journals[[name]], target = "_blank", rel = "noopener", name)))
            })),
          checkboxInput("ms_declarations_last",
            "Move funding and other statements before the references", FALSE),
          checkboxInput("ms_objects_last",
            "Move tables and figures to the end, one per page", FALSE),
          checkboxInput("ms_number_captions",
            "Number figures and tables that have no number", FALSE),
          actionButton("ms_format", "Apply journal format", class = "btn-primary",
            width = "100%"),
          uiOutput("ms_result_ui")),
        bslib::card(class = "qp-ms-review-card",
          tabsetPanel(id = "ms_tabs",
            tabPanel("Parts", value = "parts",
              radioButtons("ms_filter", NULL, c("All parts" = "all",
                "Only to review" = "review"), inline = TRUE),
              uiOutput("ms_review_ui"),
              DT::DTOutput("ms_table")),
            tabPanel("Journal styles", value = "styles",
              uiOutput("ms_styles_ui"),
              div(class = "qp-ms-profile",
                downloadButton("ms_dl_profile", "Save journal settings",
                  class = "btn-outline-primary btn-sm"),
                fileInput("ms_up_profile", NULL, accept = ".json",
                  buttonLabel = "Load journal settings", placeholder = ""))),
            tabPanel("Journal preview", value = "preview",
              uiOutput("ms_preview_ui"))))
      )
    )
  ),

  # Static help content is localized without resetting inputs.
  bslib::nav_panel(tagList(quipu_icon("circle-help"), tags$span("Help")), value = "help",
    bslib::card(class = "qp-help-card",
      quipu_card_title("book-open", "Help center"),
      div(class = "qp-help-content",
        div(class = "qp-help-hero",
          div(class = "qp-help-hero-copy",
            div(class = "qp-help-kicker", "GETTING STARTED WITH QUIPU"),
            h2("From spreadsheet to finished document"),
            p("Import your records, prepare a Word or certificate template, " ,
              "then preview and generate your documents from one workspace.")),
          div(class = "qp-help-hero-mark", quipu_icon("layers"),
              tags$span("DATA  ·  TEMPLATE  ·  EXPORT"))
        ),
        tags$nav(class = "qp-help-shortcuts", `aria-label` = "Help topics",
          tags$a(href = "#qp-help-steps", quipu_icon("list"), " Quick start"),
          tags$a(href = "#qp-help-modes", quipu_icon("file-text"), " Templates"),
          tags$a(href = "#qp-help-faq", quipu_icon("circle-help"), " FAQ"),
          tags$a(href = "#qp-help-troubleshoot", quipu_icon("triangle-alert"), " Troubleshooting")
        ),
        tags$section(id = "qp-help-steps", class = "qp-help-section",
          div(class = "qp-help-section-head",
            h3("The three-step workflow"),
            p("One row in your table corresponds to one generated document.")),
          div(class = "qp-help-steps",
            tags$article(class = "qp-help-step",
              div(class = "qp-help-step-top",
                tags$span(class = "qp-help-step-number", "01"),
                quipu_icon("file-spreadsheet")),
              h4("Load data"),
              p("In Data, choose Excel/CSV, Google Sheets, Paste or Manual. " ,
                "Select the sheet by name when available, then choose Load data."),
              tags$span(class = "qp-help-step-note", "Check the rows and column headings")),
            tags$article(class = "qp-help-step",
              div(class = "qp-help-step-top",
                tags$span(class = "qp-help-step-number", "02"),
                quipu_icon("file-text")),
              h4("Choose a template"),
              p("Open Template & generate. Select Word for an existing .docx " ,
                "or Certificate for a background image and positioned objects."),
              tags$span(class = "qp-help-step-note", "Connect fields to their data sources")),
            tags$article(class = "qp-help-step",
              div(class = "qp-help-step-top",
                tags$span(class = "qp-help-step-number", "03"),
                quipu_icon("download")),
              h4("Preview & export"),
              p("Review a sample row. Select Export, choose output " ,
                "formats and use Test mode before generating the full batch."),
              tags$span(class = "qp-help-step-note", "Download one document or a ZIP batch"))
          )
        ),
        tags$section(id = "qp-help-modes", class = "qp-help-section",
          div(class = "qp-help-section-head",
            h3("Choose your document workflow"),
            p("Word preserves your template's layout; Certificate uses an editable canvas.")),
          div(class = "qp-help-modes",
            tags$article(class = "qp-help-mode",
              div(class = "qp-help-mode-heading",
                div(class = "qp-help-mode-icon", quipu_icon("file-text")),
                div(h4("Word documents"), p("For letters, forms and official documents"))),
              tags$ol(
                tags$li("Choose Word and upload a .docx, or use the example letter."),
                tags$li("Open Fields to map ", tags$code("{{name}}"),
                  " and other placeholders to table columns or manual values."),
                tags$li("Choose Text, QR code or Image where supported; review the PDF preview."),
                tags$li("Use Settings for the PDF conversion engine and saved field mappings."))
            ),
            tags$article(class = "qp-help-mode",
              div(class = "qp-help-mode-heading",
                div(class = "qp-help-mode-icon qp-help-mode-icon-gold", quipu_icon("file-image")),
                div(h4("Certificates"), p("For designs with text, photos and QR elements"))),
              tags$ol(
                tags$li("Choose Certificate and upload a PNG/JPG background, " ,
                  "or open the example certificate."),
                tags$li("Add Text, Image or QR objects, then select an object to edit it."),
                tags$li("Use Data connections for placeholders and the Properties tab " ,
                  "for appearance and placement."),
                tags$li("Switch between Edit and Preview; use Save design to keep your layout."))
            )
          )
        ),
        tags$section(id = "qp-help-faq", class = "qp-help-section",
          div(class = "qp-help-section-head",
            h3("Frequently asked questions"),
            p("Short answers to common questions about data and document generation.")),
          div(class = "qp-help-faq",
            tags$details(open = "open",
              tags$summary("Do I need a spreadsheet for one document?"),
              p("No. Fields may be entered manually. If all fields use manually " ,
                "entered values, Quipu can generate a single document.")),
            tags$details(
              tags$summary("Why can't I see the tabs in Google Sheets?"),
              p("Enter a complete Google Sheets URL. For a private spreadsheet, " ,
                "connect an account with access first. After authorization, " ,
                "Quipu can retrieve the available sheet names.")),
            tags$details(
              tags$summary("How do I format a manuscript for a journal?"),
              p("Open Manuscript, upload your Word file and the journal's Word template, check the parts marked to review, and apply the journal format. Set the citation style in Zotero, Mendeley or EndNote first.")),
            tags$details(
              tags$summary("Can Google Sheets contain images?"),
              p("Use public HTTPS image URLs or shared Google Drive file links " ,
                "(Anyone with the link, Viewer). Private Drive links require authorization and are not downloaded " ,
                "as public URLs. Native Google Sheets cell images " ,
                "and IMAGE() formulas are available when the Apps Script bridge is configured.")),
            tags$details(
              tags$summary("What happens when a field name differs from the column?"),
              p("Use Fields (Word) or Data connections (Certificate) to map it. " ,
                "Matching is normally automatic when names differ only in " ,
                "capitalization or accents, for example ",
                tags$code("Institución"), " and ", tags$code("{{institucion}}"), ".")),
            tags$details(
              tags$summary("How do QR codes and automatic fields work?"),
              p("Map a field as QR code in Word, or add a QR object in Certificate. " ,
                "The automatic fields ", tags$code("{{hoy}}"),
                " and ", tags$code("{{n}}"),
                " represent today's date in Spanish and the row number.")),
            tags$details(
              tags$summary("Why might the PDF preview look different from Word?"),
              p("Rendering depends on the configured PDF conversion engine " ,
                "and installed fonts. Check the final DOCX in Microsoft Word " ,
                "before distributing official documents."))
          )
        ),
        tags$section(id = "qp-help-troubleshoot", class = "qp-help-section qp-help-section-last",
          div(class = "qp-help-section-head",
            h3("If something does not work"),
            p("Check these items before creating a full batch.")),
          div(class = "qp-help-troubleshoot",
            div(class = "qp-help-tip",
              quipu_icon("circle-check"),
              div(h4("No rows or wrong values"),
                  p("Confirm the selected sheet and inspect Data preview. " ,
                    "Make sure your template fields use the intended columns."))),
            div(class = "qp-help-tip",
              quipu_icon("settings"),
              div(h4("PDF conversion unavailable"),
                  p("In Word → Settings, check whether dxpdf is available. " ,
                    "The certificate image workflow does not require a Word converter."))),
            div(class = "qp-help-tip",
              quipu_icon("info"),
              div(h4("Large batches or missing assets"),
                  p("Generate the first row in Test mode. Check image URLs, " ,
                    "QR inputs and the export log before processing all rows.")))
          )
        )
      )
    )
  ),

  bslib::nav_spacer(),
  bslib::nav_item(tags$a(href = "https://github.com/Vyxugo/QuipuDocs/issues",
    target = "_blank", rel = "noopener noreferrer", class = "nav-link",
    title = "Report an issue with Quipu", icon("heart"), " SUPPORT")),
  bslib::nav_item(tags$a(href = "https://github.com/Vyxugo/QuipuDocs",
    target = "_blank", rel = "noopener noreferrer", class = "nav-link",
    title = "Official Quipu repository",
    icon("github"), " REPOSITORY")),
  bslib::nav_item(tags$span(class = "nav-link qp-version",
    paste("QUIPU", utils::packageVersion("QuipuDocs")))),
  bslib::nav_item(div(class = "qp-language-select",
    tags$span("Language / Idioma", id = "qp-language-label",
      class = "visually-hidden"),
    tags$button(
      id = "qp-language-trigger", type = "button",
      class = "qp-language-trigger",
      `aria-haspopup` = "listbox", `aria-expanded` = "false",
      `aria-controls` = "qp-language-options",
      `aria-labelledby` = "qp-language-label qp-language-current",
      shiny::icon("globe", class = "qp-language-globe"),
      tags$span("English", id = "qp-language-current"),
      quipu_icon("chevron-down")
    ),
    tags$div(
      id = "qp-language-options", class = "qp-language-menu",
      role = "listbox", `aria-label` = "Language / Idioma",
      hidden = "hidden",
      tags$div(class = "qp-language-option is-selected",
        role = "option", tabindex = "-1", `data-language` = "en",
        `aria-selected` = "true",
        tags$span("English"),
        tags$span(class = "qp-language-check", `aria-hidden` = "true",
          shiny::icon("check"))),
      tags$div(class = "qp-language-option",
        role = "option", tabindex = "-1", `data-language` = "es",
        `aria-selected` = "false",
        tags$span("Español"),
        tags$span(class = "qp-language-check", `aria-hidden` = "true",
          shiny::icon("check")))
    )
  ))
))

ui


