# -------------------------------------------------------------------------
# Chasqui-----------------------------------------------------------------
# -------------------------------------------------------------------------
#> open https://github.com/Vyxugo/chasqui
#> authors .:  Victor-Hugo Baldera Chapoñan and Flavio Lozano-Isla
#> date .: 2026-10-15
# -------------------------------------------------------------------------

# -------------------------------------------------------------------------
# packages --------------------------------------------------------------
# -------------------------------------------------------------------------


# app -------------------------------------------------------------------
# -------------------------------------------------------------------------


tema <- bslib::bs_theme(version = 5, bootswatch = "sandstone", success = "#7DC242", primary = "#325D88")

titulo <- function(icono, texto) bslib::card_header(class = "ch-title", icon(icono), " ", texto)
verde <- function(...) actionButton(..., class = "btn-success rounded-pill btn-sm")

ui <- bslib::page_navbar(
  title = tags$span(class = "marca", tags$img(src = "chakana.svg", height = 24, class = "me-2"), "CHASQUI"),
  id = "nav", theme = tema, fillable = FALSE, window_title = "Chasqui",
  header = tags$head(tags$link(rel = "stylesheet", href = "chasqui.css"),
                     tags$script(src = "chasqui.js"),
                     tags$script(src = "chasqui-studio.js")),

  # -----------------------------------------------------------------------
  # DATA
  # -----------------------------------------------------------------------
  bslib::nav_panel(tagList(icon("database"), "Data"), value = "data",
    div(class = "ch-data-page",
      bslib::layout_columns(col_widths = c(3, 9),
        bslib::card(class = "ch-data-import",
          titulo("database", "Data source"),
          div(class = "ch-data-sources",
            radioButtons("origen", "Source", c("Excel / CSV" = "archivo",
              "Google Sheets" = "google", "Paste" = "pegar", "Manual" = "manual"),
              inline = TRUE)),
          div(class = "ch-data-source-fields",
            conditionalPanel("input.origen == 'archivo'",
              fileInput("archivo", "File", accept = c(".xlsx", ".xls", ".csv", ".tsv"),
                buttonLabel = "Choose file", placeholder = "No file selected")),
            conditionalPanel("input.origen == 'google'",
              textInput("url", "Google Sheets URL",
                placeholder = "https://docs.google.com/spreadsheets/d/..."),
              uiOutput("google_login_ui"),
              tags$small(class = "ch-data-google-note", title =
                "For photos, use direct HTTPS image URLs in sheet cells. Native cell images and IMAGE() formulas are not supported for Google Sheets.",
                "Images: HTTPS links only.")),
            conditionalPanel("input.origen == 'pegar'",
              textAreaInput("pegado", "Paste cells with column headings", rows = 5)),
            conditionalPanel("input.origen == 'archivo' || input.origen == 'google'",
              textInput("hoja", "Sheet (name or number)", value = "1")),
            conditionalPanel("input.origen == 'manual'",
              textInput("man_cols", "Columns (separated by commas)", value = "name, position"),
              div(class = "ch-data-manual-actions",
                verde("man_crear", "Create table"),
                verde("man_campos", "Use template fields"),
                verde("man_fila_add", "+ Add row"),
                actionButton("man_fila_del", "Remove rows", class = "btn-outline-danger btn-sm")),
              tags$small(class = "text-muted", "Double-click a cell to edit."))),
          div(class = "ch-data-load-actions",
            actionButton("cargar", textOutput("txt_cargar", inline = TRUE),
              class = "btn-primary", width = "100%"),
            uiOutput("datos_error")),
          tags$details(class = "ch-data-examples",
            tags$summary(icon("flask"), " Try example data"),
            div(class = "ch-data-example-buttons",
              verde("ej_oficios", "Word example"),
              verde("ej_certs", "Certificate example")))
        ),
        bslib::card(class = "ch-data-preview",
          titulo("table", "Data preview"),
          div(class = "ch-data-summary-row",
            uiOutput("msg_datos"),
            uiOutput("continuar_datos")),
          div(class = "ch-data-table-area",
            conditionalPanel("input.origen == 'manual'", DT::DTOutput("tabla_manual")),
            conditionalPanel("input.origen != 'manual'", DT::DTOutput("tabla")))
        )
      )
    )
  ),

  # -----------------------------------------------------------------------
  # TEMPLATE & GENERATE
  # -----------------------------------------------------------------------
  bslib::nav_panel(tagList(icon("pen-ruler"), "Template & generate"), value = "template",
    div(class = "ch-template-workspace",
      # Shared document-mode header. Keep the original Shiny input id `tipo`.
      div(class = "ch-workspace-header",
        div(class = "ch-workspace-brand", icon("layer-group"), "Chasqui Studio"),
        div(class = "ch-workspace-type-switch",
          radioButtons("tipo", NULL, c("Word" = "word", "Certificate" = "imagen"), inline = TRUE)),
        conditionalPanel("input.tipo == 'word'",
          div(class = "ch-word-quick-actions",
            div(class = "ch-word-preview-controls",
              tags$label(`for` = "fila_prev_word", class = "ch-word-row-label", "Row"),
              numericInput("fila_prev_word", NULL, 1, min = 1, width = "52px"),
              div(class = "ch-word-row-count", textOutput("pie_vista_word"))),
            tags$button(type = "button", id = "ch_word_fields_jump",
              class = "btn btn-outline-primary btn-sm", icon("list"), " Fields"),
            tags$button(type = "button", id = "ch_word_export_jump",
              class = "btn btn-primary btn-sm", `aria-expanded` = "false",
              `aria-controls` = "ch_studio_export_card", icon("download"), " Export options"))),
        conditionalPanel("input.tipo == 'imagen'",
          div(class = "ch-studio-toolbar",
            div(class = "ch-studio-tools",
              verde("el_add", tagList(icon("font"), " Text")),
              verde("el_add_image", tagList(icon("image"), " Image")),
              verde("el_add_qr", tagList(icon("qrcode"), " QR")),
              actionButton("el_duplicate", tagList(icon("clone"), " Duplicate"), class = "btn-outline-secondary btn-sm"),
              actionButton("el_del", tagList(icon("trash"), " Delete"), class = "btn-outline-danger btn-sm")),
            div(class = "ch-studio-toolbar-right",
              radioButtons("studio_mode", NULL, c("Edit" = "edit", "Preview" = "preview"),
                inline = TRUE, selected = "edit"),
              downloadButton("dl_diseno", "Save design", class = "btn-outline-primary btn-sm"),
              tags$button(type = "button", id = "studio_export_toggle",
                class = "btn btn-primary btn-sm", `aria-expanded` = "false",
                `aria-controls` = "ch_studio_export_card",
                icon("download"), " Export"))
          )
        )
      ),

      # Word retains its established workflow and field IDs; only the layout
      # changes. The Word template remains the authority for page formatting.
      conditionalPanel("input.tipo == 'word'",
        div(class = "ch-word-workspace",
          div(class = "ch-word-sidebar",
            div(class = "ch-word-sidebar-tabs", role = "tablist", `aria-label` = "Word tools",
              tags$button(type = "button", class = "ch-word-tab is-active", `data-word-tab` = "template", `aria-selected` = "true", "Template"),
              tags$button(type = "button", class = "ch-word-tab", `data-word-tab` = "fields", `aria-selected` = "false", "Fields"),
              tags$button(type = "button", class = "ch-word-tab", `data-word-tab` = "settings", `aria-selected` = "false", "Settings")),
            div(class = "ch-word-side-body",
            div(class = "ch-word-pane is-active", `data-word-pane` = "template",
              bslib::card(class = "ch-word-template-card", titulo("file-lines", "Word template"),
              fileInput("up_docx", NULL, accept = ".docx",
                buttonLabel = "Browse .docx...", placeholder = "No file selected"),
              verde("usar_oficio", "Use the example letter")
            )),
            div(class = "ch-word-pane", `data-word-pane` = "fields",
            bslib::card(id = "ch_word_fields", class = "ch-word-fields-card",
              titulo("sliders", "Fields & data sources"),
              p(class = "ch-word-section-note",
                "Link fields to table columns or enter a value. The Word template controls the layout."),
              div(class = "ch-word-fields-list", uiOutput("mapeo"))
            )),
            div(class = "ch-word-pane", `data-word-pane` = "settings",
              bslib::card(class = "ch-word-settings-card", titulo("sliders", "Word settings"),
              uiOutput("word_qr_options"),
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
              div(class = "ch-word-settings-actions",
                downloadButton("dl_config", "Save settings", class = "btn-outline-primary btn-sm"),
                fileInput("up_config", NULL, accept = ".json", buttonLabel = "Load settings", placeholder = ""))
            ))
            )
          ),
          tags$div(id = "ch_word_sidebar_splitter", class = "ch-word-sidebar-splitter", role = "separator",
            tabindex = "0", `aria-label` = "Resize Word tools panel", `aria-orientation` = "vertical"),
          div(class = "ch-word-preview",
            bslib::card(class = "ch-word-preview-card",
              div(class = "ch-word-preview-stage", uiOutput("vista_ui"))
            )
          )
        )
      ),

      # Certificate workspace: fixed tools, scrolling left inspector, wide canvas.
      conditionalPanel("input.tipo == 'imagen'",
        div(class = "ch-studio",
          div(class = "ch-studio-formatbar", id = "studio_formatbar", role = "toolbar",
              `aria-label` = "Selected text formatting",
            tags$span(class = "ch-studio-format-label", icon("font"), " Text"),
            tags$label(class = "ch-studio-sr-only", `for` = "studio_font_family", "Font family"),
            tags$select(id = "studio_font_family", class = "ch-studio-format-font form-select form-select-sm",
              tags$option(value = "serif", "Serif"),
              tags$option(value = "sans", "Sans"),
              tags$option(value = "mono", "Monospace"),
              tags$option(value = "Arial", "Arial"),
              tags$option(value = "Calibri", "Calibri"),
              tags$option(value = "Georgia", "Georgia"),
              tags$option(value = "Times New Roman", "Times New Roman"),
              tags$option(value = "Verdana", "Verdana"),
              tags$option(value = "DejaVu Sans", "DejaVu Sans")),
            tags$label(class = "ch-studio-sr-only", `for` = "studio_font_size", "Text size"),
            tags$input(id = "studio_font_size", type = "number", min = "6", max = "400",
              step = "1", value = "24", class = "form-control form-control-sm ch-studio-format-size",
              title = "Text size (relative to certificate width)"),
            tags$span(class = "ch-studio-format-separator"),
            tags$button(type = "button", class = "ch-studio-format-btn", id = "studio_font_bold",
              `data-studio-format` = "negrita", title = "Bold", `aria-label` = "Bold",
              `aria-pressed` = "false", tags$b("B")),
            tags$button(type = "button", class = "ch-studio-format-btn", id = "studio_font_italic",
              `data-studio-format` = "cursiva", title = "Italic", `aria-label` = "Italic",
              `aria-pressed` = "false", tags$i("I")),
            tags$span(class = "ch-studio-format-separator"),
            tags$button(type = "button", class = "ch-studio-format-btn", id = "studio_font_left",
              `data-studio-format` = "alineacion", `data-value` = "izquierda",
              title = "Align left", `aria-label` = "Align left", `aria-pressed` = "false", icon("align-left")),
            tags$button(type = "button", class = "ch-studio-format-btn", id = "studio_font_center",
              `data-studio-format` = "alineacion", `data-value` = "centro",
              title = "Align center", `aria-label` = "Align center", `aria-pressed` = "false", icon("align-center")),
            tags$button(type = "button", class = "ch-studio-format-btn", id = "studio_font_right",
              `data-studio-format` = "alineacion", `data-value` = "derecha",
              title = "Align right", `aria-label` = "Align right", `aria-pressed` = "false", icon("align-right")),
            tags$button(type = "button", class = "ch-studio-format-btn", id = "studio_font_justify",
              `data-studio-format` = "alineacion", `data-value` = "justificado",
              title = "Justify text", `aria-label` = "Justify text", `aria-pressed` = "false", icon("align-justify")),
            tags$span(class = "ch-studio-format-separator"),
            tags$label(class = "ch-studio-format-color-label", `for` = "studio_font_color", "Color"),
            tags$input(type = "color", id = "studio_font_color", value = "#000000",
              title = "Text color", `aria-label` = "Text color"),
            tags$span(id = "studio_format_hint", class = "ch-studio-format-hint")),
          div(class = "ch-studio-grid",
            div(class = "ch-studio-sidebar", id = "studio_sidebar",
              div(class = "ch-studio-sidebar-tabs", role = "tablist",
                `aria-label` = "Certificate editor panels",
                tags$button(type = "button", class = "ch-studio-tab is-active",
                  role = "tab", `aria-selected` = "true", `data-studio-tab` = "data", "Data"),
                tags$button(type = "button", class = "ch-studio-tab",
                  role = "tab", `aria-selected` = "false", `data-studio-tab` = "objects", "Objects"),
                tags$button(type = "button", class = "ch-studio-tab",
                  role = "tab", `aria-selected` = "false", `data-studio-tab` = "properties", "Properties")
              ),
              div(class = "ch-studio-sidebar-body",
                div(class = "ch-studio-pane", `data-studio-pane` = "objects", role = "tabpanel",
                  div(class = "ch-studio-section",
                    h5(icon("layer-group"), " Objects"),
                    radioButtons("el_sel", NULL, choices = c("(no elements yet)" = ""))
                  )
                ),
                div(class = "ch-studio-pane", `data-studio-pane` = "properties", role = "tabpanel",
                  div(class = "ch-studio-section",
                    h5(icon("sliders"), " Properties"),
                    conditionalPanel("input.el_sel == ''",
                      p(class = "text-muted", "Select an object to edit its content, source and appearance.")),
                    conditionalPanel("input.el_sel != ''",
                      radioButtons("el_tipo", "Object type", c("Text" = "texto", "QR code" = "qr",
                        "Image" = "imagen"), inline = TRUE),
                      textAreaInput("el_texto", "Content or {{field}}", rows = 2),
                      conditionalPanel("input.el_tipo == 'texto'",
                        div(class = "ch-studio-field-actions",
                          selectizeInput("el_campo", "Insert field", choices = NULL,
                            options = list(create = TRUE), width = "100%"),
                          tags$button(type = "button", id = "studio_insert_field",
                            class = "btn btn-outline-primary btn-sm",
                            icon("plus"), " Insert"),
                          tags$span(class = "ch-studio-sr-only", "Insert a field at the text cursor."))),
                      uiOutput("studio_source_select"),
                      tags$details(class = "ch-studio-details",
                        tags$summary("Advanced"),
                        div(class = "ch-studio-two",
                          sliderInput("el_x", "Horizontal (%)", 0, 100, 50, step = 0.5),
                          sliderInput("el_y", "Vertical (%)", 0, 100, 50, step = 0.5)),
                        conditionalPanel("input.el_tipo == 'texto'",
                          sliderInput("el_ancho", "Text box width (%) · 0 = auto", 0, 100, 0, step = 0.5),
                          sliderInput("el_alto_texto", "Text box height (%) · 0 = auto", 0, 100, 0, step = 0.5)),
                        conditionalPanel("input.el_tipo == 'imagen'",
                          div(class = "ch-studio-two",
                            sliderInput("el_image_width", "Width (%)", 1, 100, 20, step = 1),
                            sliderInput("el_image_height", "Height (%)", 1, 100, 25, step = 1)))),
                      conditionalPanel("input.el_tipo == 'qr'",
                        sliderInput("el_tam", "QR size", 6, 400, 110, step = 1)),
                      conditionalPanel("input.el_tipo == 'qr'",
                        radioButtons("el_qr_fondo", "Background", c("White" = "white",
                          "Transparent" = "transparent"), inline = TRUE)),
                      conditionalPanel("input.el_tipo == 'imagen'",
                        radioButtons("el_image_fit", "Image framing", c("Fit" = "fit",
                          "Fill" = "fill"), inline = TRUE)),
                      conditionalPanel("input.el_tipo == 'qr'",
                        div(class = "ch-studio-color-row", tags$label(`for` = "el_color", "Color"),
                          tags$input(type = "color", id = "el_color", value = "#000000",
                            class = "form-control form-control-color")))
                    )
                  )
                ),
                div(class = "ch-studio-pane is-active", `data-studio-pane` = "data", role = "tabpanel",
                  div(class = "ch-studio-section",
                    h5(icon("file-image"), " Background"),
                    fileInput("up_img", NULL, accept = c(".png", ".jpg", ".jpeg"),
                      buttonLabel = "Choose image", placeholder = "No file selected"),
                    verde("usar_cert", "Example certificate")
                  ),
                  div(class = "ch-studio-section",
                    h5(icon("database"), " Data connections"),
                    uiOutput("studio_mapeo")
                  ),
                  div(class = "ch-studio-section",
                    tags$details(class = "ch-studio-details",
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
            tags$div(id = "studio_sidebar_splitter", class = "ch-studio-sidebar-splitter",
              role = "separator", tabindex = "0", `aria-orientation` = "vertical",
              `aria-label` = "Resize the inspector panel"),
            div(class = "ch-studio-main",
              div(class = "ch-studio-canvas-head",
                div(class = "ch-studio-row-control",
                  tags$label(`for` = "fila_prev", "Row"),
                  numericInput("fila_prev", NULL, 1, min = 1, width = "74px"),
                  textOutput("pie_vista", inline = TRUE)),
                div(class = "ch-studio-zoom",
                  tags$button(type = "button", id = "studio_zoom_out", class = "btn btn-outline-secondary btn-sm", "−"),
                  tags$span(id = "studio_zoom_label", "Fit"),
                  tags$button(type = "button", id = "studio_zoom_in", class = "btn btn-outline-secondary btn-sm", "+"),
                  tags$button(type = "button", id = "studio_zoom_fit", class = "btn btn-outline-secondary btn-sm", "Fit"),
                  tags$button(type = "button", id = "studio_zoom_100", class = "btn btn-outline-secondary btn-sm",
                    title = "100% of fitted size", "100%"))
              ),
              div(class = "ch-studio-viewport",
                div(id = "studio_canvas_shell", class = "ch-studio-canvas-shell",
                  div(id = "studio_canvas", class = "ch-studio-canvas", role = "application",
                    `aria-label` = "Interactive certificate canvas")),
                div(id = "studio_exact_preview", class = "ch-studio-exact-preview",
                  imageOutput("vista", height = "auto"))),
              div(class = "ch-studio-hint ch-studio-sr-only", id = "studio_hint",
                "Click an object to edit it. The preview uses the export engine.")
            )
          )
        )
      ),
      # One shared exporter, used by Word and certificates (no duplicate IDs).
      bslib::card(id = "ch_studio_export_card", class = "ch-studio-export",
                titulo("download", "Create the documents"),
                tags$button(type = "button", id = "studio_export_close",
                  class = "ch-studio-export-close btn btn-outline-secondary btn-sm",
                  `aria-label` = "Close export panel", "×"),
                checkboxGroupInput("formatos", "Output formats", c("PNG image" = "png", "PDF" = "pdf"), selected = "pdf"),
                textInput("patron", "Name of each file", value = "", placeholder = "{{n}}_{{name}}"),
                checkboxInput("prueba", "Test mode: first row only", TRUE),
                uiOutput("resumen_gen"),
                div(class = "d-flex gap-2 flex-wrap",
                  actionButton("generar", tagList(icon("wand-magic-sparkles"), " Generate documents"), class = "btn-primary"),
                  downloadButton("dl_zip", "Download all (.zip)", class = "btn-outline-primary"),
                  downloadButton("dl_uno", "Only the one in the preview", class = "btn-outline-primary")),
                verbatimTextOutput("log"), tableOutput("archivos")
              )
    )
  ),

  # -----------------------------------------------------------------------
  # HELP
  # -----------------------------------------------------------------------
  bslib::nav_panel(tagList(icon("circle-question"), "Help"), value = "help",
                   bslib::card(
                     titulo("book-open", "How it works"),
                     tags$ol(
                       tags$li(strong("Data: "), "a table with one row per document (Excel, CSV, Google Sheets or pasted). It is optional if you only make one document."),
                       tags$li(strong("Template & generate: "), "choose a Word file (with fields like {{name}}, {{position}}...) or a background image. ",
                               "The app detects the fields of your template; for each one you pick a column of the table or type it by hand. ",
                               "You see the document right away and generate it from the same screen.")
                     ),
                     h5("Simple rules"),
                     tags$ul(
                       tags$li("If a column header has the same name as a field, it is chosen automatically (capital letters and accents do not matter: ", code("Institución"), " = ", code("{{institucion}}"), ")."),
                       tags$li("What you type by hand is the same in every document (for example the letter number, the subject or the date). What comes from a column changes in every row."),
                       tags$li("Word fields can be renamed, removed or added from 'Edit the Word fields'. For dates choose 'Today's date', 'Pick a date' or type it."),
                       tags$li("No Excel? Choose 'Type the table by hand' in step 1 and add the rows there."),
                       tags$li("If every field is typed by hand, a single document is created (like a quick form)."),
                       tags$li(strong("QR codes: "), "use any Word field (for example ", code("{{verification}}"),
                               ") and choose QR code in Render as. It also works inside supported Word shapes. ",
                               "QR is optional. In background images add QR or Image elements, link {{fields}} to Source, then adjust position and size. QR squares use relative image sizing."),
                       tags$li("Automatic fields: ", code("{{hoy}}"), " (today's date, written in Spanish) and ", code("{{n}}"), " (row number)."),
                       tags$li("'Save settings' remembers which column goes in each field and the typed values, so you do not repeat it."),
                       tags$li("Word documents have one PDF preview made with LibreOffice. Its layout may differ slightly from Microsoft Word; verify the exported DOCX before distribution."),
                       tags$li("On Windows, choose 'Configure PDF engine' to set up LibreOffice with WinGet. Image certificates do not require it.")
                     )
                   )
  ),

  bslib::nav_spacer(),
  bslib::nav_item(tags$a(href = "https://github.com/Vyxugo/chasqui/issues", target = "_blank", class = "nav-link", icon("heart"), " SUPPORT")),
  bslib::nav_item(tags$a(href = "https://github.com/Vyxugo/chasqui", target = "_blank", class = "nav-link", icon("github"),
                         paste(" chasqui", "0.3.0")))
)

ui

# -------------------------------------------------------------------------
# Chasqui end code---------------------------------------------------------
# -------------------------------------------------------------------------
