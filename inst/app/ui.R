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
                     if (all(file.exists(file.path(system.file("app", "www", package = "chasqui"),
                         "vendor", c("jszip.min.js", "docx-preview.min.js")))))
                       tagList(tags$script(src = "vendor/jszip.min.js"),
                               tags$script(src = "vendor/docx-preview.min.js")),
                     tags$script(src = "chasqui.js")),

  # -----------------------------------------------------------------------
  # DATA
  # -----------------------------------------------------------------------
  bslib::nav_panel(tagList(icon("database"), "Data"), value = "data",
                   bslib::layout_columns(col_widths = c(4, 8),
                                         bslib::card(
                                           titulo("table", "Where does your data come from?"),
                                           radioButtons("origen", NULL, c("Upload Excel or CSV" = "archivo",
                                                                          "Google Sheets" = "google",
                                                                          "Paste from Excel / Sheets" = "pegar",
                                                                          "Type the table by hand" = "manual")),
                                           conditionalPanel("input.origen == 'archivo'",
                                                            fileInput("archivo", NULL, accept = c(".xlsx", ".xls", ".csv", ".tsv"),
                                                                      buttonLabel = "Browse...", placeholder = "No file selected")),
                                           conditionalPanel("input.origen == 'google'",
                                                            textInput("url", "Sheet URL", placeholder = "https://docs.google.com/spreadsheets/d/..."),
                                                            checkboxInput("privada", "The sheet is private (sign in with Google)", FALSE),
                                                            p(class = "text-muted small",
                                                              "For photos, enter direct HTTPS image URLs in the spreadsheet cells. ",
                                                              "Native in-cell pictures and IMAGE() formulas are not supported for Google Sheets. ",
                                                              "Select Render as = Image to insert photos into Word.")),
                                           conditionalPanel("input.origen == 'pegar'",
                                                            textAreaInput("pegado", "Copy the cells (with headers) and paste them here", rows = 6)),
                                           conditionalPanel("input.origen == 'archivo' || input.origen == 'google'",
                                                            textInput("hoja", "Sheet (name or number)", value = "1")),
                                           conditionalPanel("input.origen == 'manual'",
                                                            textInput("man_cols", "Columns (separated by commas)", value = "name, position"),
                                                            div(class = "d-flex gap-2 flex-wrap mb-2",
                                                                verde("man_crear", "Create table"),
                                                                verde("man_campos", "Use the template fields")),
                                                            div(class = "d-flex gap-2 flex-wrap mb-2",
                                                                verde("man_fila_add", "+ Add row"),
                                                                actionButton("man_fila_del", "Remove selected rows", class = "btn-outline-danger btn-sm rounded-pill")),
                                                            p(class = "text-muted small", "Double-click a cell to type.")),
                                           actionButton("cargar", textOutput("txt_cargar", inline = TRUE), class = "btn-primary", width = "100%"),
                                           hr(),
                                           p(class = "text-muted small", "Only one document? Skip this step and type everything by hand in step 2."),
                                           p(class = "text-muted small", "Want to try it? Load a complete example (data + template):"),
                                           div(class = "d-flex gap-2 flex-wrap",
                                               verde("ej_oficios", "Example: official letters (Word)"),
                                               verde("ej_certs", "Example: certificates (image)"))
                                         ),
                                         bslib::card(
                                           titulo("eye", "Table preview (one row = one document)"),
                                           uiOutput("msg_datos"),
                                           conditionalPanel("input.origen == 'manual'", DT::DTOutput("tabla_manual")),
                                           conditionalPanel("input.origen != 'manual'", DT::DTOutput("tabla"))
                                         )
                   )
  ),

  # -----------------------------------------------------------------------
  # TEMPLATE & GENERATE
  # -----------------------------------------------------------------------
  bslib::nav_panel(tagList(icon("pen-ruler"), "Template & generate"), value = "template",
                   bslib::layout_columns(col_widths = c(5, 7),

                                         div(
                                           bslib::card(
                                             titulo("file-lines", "Choose the template"),
                                             radioButtons("tipo", NULL, c("Word (.docx) with {{fields}}" = "word",
                                                                          "Background image (.png / .jpg)" = "imagen"), inline = TRUE),
                                             conditionalPanel("input.tipo == 'word'",
                                                              fileInput("up_docx", NULL, accept = ".docx", buttonLabel = "Browse .docx...", placeholder = "No file selected"),
                                                              verde("usar_oficio", "Use the example letter")),
                                             conditionalPanel("input.tipo == 'imagen'",
                                                              fileInput("up_img", NULL, accept = c(".png", ".jpg", ".jpeg"), buttonLabel = "Browse image...", placeholder = "No file selected"),
                                                              verde("usar_cert", "Use the example certificate"))
                                           ),

                                           bslib::card(
                                             titulo("sliders", "Fields: where does each value come from?"),
                                             p(class = "text-muted small mb-1",
                                               "Each field of your template appears below. Select a source for each field. In Word templates, also choose whether it appears as Text, QR code, or Image. Image supports HTTPS links and Excel in-cell pictures."),
                                             uiOutput("mapeo"),
                                             conditionalPanel("input.tipo == 'word'",
                                                              bslib::accordion(open = FALSE, id = "acc_campos",
                                                                               bslib::accordion_panel("Edit the Word fields (rename, remove, add)",
                                                                                                      h6("Rename or remove a field"),
                                                                                                      selectInput("ed_campo", "Field", choices = NULL),
                                                                                                      textInput("ed_nuevo", "New name", placeholder = "e.g. place"),
                                                                                                      div(class = "d-flex gap-2 mb-2",
                                                                                                          actionButton("ed_renombrar", "Rename", class = "btn-primary btn-sm"),
                                                                                                          actionButton("ed_quitar", "Remove from Word", class = "btn-outline-danger btn-sm")),
                                                                                                      hr(),
                                                                                                      h6("Add a field"),
                                                                                                      p(class = "text-muted small", "Choose (or type) existing text in Word to turn it into a field. You can select QR code in Render as; no special field name is required."),
                                                                                                      selectizeInput("ag_texto", "Text in the Word file", choices = NULL,
                                                                                                                     options = list(create = TRUE, placeholder = "Choose or type the exact text")),
                                                                                                      textInput("ag_campo", "Name of the new field", placeholder = "e.g. city"),
                                                                                                      actionButton("ag_agregar", "Turn into a field", class = "btn-primary btn-sm"),
                                                                                                      hr(),
                                                                                                      div(class = "d-flex gap-2 flex-wrap",
                                                                                                          actionButton("ed_restaurar", "Back to the original Word", class = "btn-outline-secondary btn-sm"),
                                                                                                          downloadButton("dl_plantilla", "Save edited Word", class = "btn-outline-primary btn-sm"))))),
                                             div(class = "d-flex gap-2 mt-2 align-items-center",
                                                 downloadButton("dl_config", "Save settings", class = "btn-outline-primary btn-sm"),
                                                 fileInput("up_config", NULL, accept = ".json", buttonLabel = "Load settings", placeholder = "", width = "60%"))
                                           ),

                                           conditionalPanel("input.tipo == 'imagen'",
                                                            bslib::card(
                                                              titulo("layer-group", "Certificate design"),
                                                              div(class = "d-flex gap-2 mb-3 flex-wrap",
                                                                  verde("el_add", "Text"),
                                                                  verde("el_add_qr", "QR (optional)")),
                                                              bslib::accordion(id = "acc_diseno", open = c("Elements", "Position and size"),
                                                                               bslib::accordion_panel("Elements",
                                                                                                      radioButtons("el_sel", NULL, choices = c("(no elements yet)" = "0")),
                                                                                                      actionButton("el_del", "Remove this element", class = "btn-outline-danger btn-sm mb-2"),
                                                                                                      radioButtons("el_tipo", "This element is", c("Text" = "texto", "QR code" = "qr"), inline = TRUE),
                                                                                                      textAreaInput("el_texto", "Content (text, or the QR link; it can include {{fields}})", rows = 3),
                                                                                                      div(class = "d-flex gap-2 align-items-end",
                                                                                                          selectizeInput("el_campo", "Insert field", choices = NULL, options = list(create = TRUE), width = "70%"),
                                                                                                          actionButton("el_insertar", "Insert", class = "btn-primary btn-sm mb-3"))),
                                                                               bslib::accordion_panel("Position and size",
                                                                                                      p(class = "text-muted small", "You can also click on the preview to move the element."),
                                                                                                      sliderInput("el_x", "Horizontal (%)", 0, 100, 50, step = 0.5),
                                                                                                      sliderInput("el_y", "Vertical (%)", 0, 100, 50, step = 0.5),
                                                                                                      sliderInput("el_tam", "Font size (for a QR: size of the square)", 6, 400, 24, step = 1),
                                                                                                      sliderInput("el_ancho", "Maximum block width (%, 0 = one line)", 0, 100, 0, step = 1)),
                                                                               bslib::accordion_panel("Font and color",
                                                                                                      div(class = "d-flex gap-3 align-items-end",
                                                                                                          div(tags$label("Color", class = "form-label"),
                                                                                                              tags$input(type = "color", id = "el_color", value = "#000000", class = "form-control form-control-color")),
                                                                                                          selectizeInput("el_fuente", "Font", c("serif", "sans", "mono"), options = list(create = TRUE), width = "55%")),
                                                                                                      radioButtons("el_alin", "Alignment", c("Center" = "centro", "Left" = "izquierda", "Right" = "derecha"), inline = TRUE),
                                                                                                      checkboxInput("el_negrita", "Bold", FALSE),
                                                                                                      checkboxInput("el_cursiva", "Italic", FALSE)),
                                                                               bslib::accordion_panel("Save or load the design",
                                                                                                      div(class = "d-flex gap-2",
                                                                                                          downloadButton("dl_diseno", "Save design", class = "btn-outline-primary btn-sm"),
                                                                                                          fileInput("up_diseno", NULL, accept = ".json", buttonLabel = "Load design", placeholder = "", width = "60%")))
                                                              )
                                                            )
                                           )
                                         ),

                                         div(class = "sticky-vista",
                                             bslib::card(
                                               titulo("eye", "Preview of your document"),
                                               div(class = "d-flex gap-4 align-items-end flex-wrap",
                                                   numericInput("fila_prev", "Show row", 1, min = 1, width = "120px"),
                                                   uiOutput("modo_vista_ui")),
                                               uiOutput("vista_ui"),
                                               p(class = "text-muted small mb-0", textOutput("pie_vista", inline = TRUE))
                                             ),
                                             bslib::card(
                                               titulo("download", "Create the documents"),
                                               bslib::layout_columns(col_widths = c(6, 6),
                                                                     div(
                                                                       checkboxGroupInput("formatos", "Output formats", choices = c("Word (.docx)" = "docx", "PDF" = "pdf"), selected = "docx"),
                                                                       uiOutput("estado_lo"),
                                                                       uiOutput("qr_cm_ui"),
                                                                       uiOutput("image_cm_ui")),
                                                                     div(
                                                                       textInput("patron", "Name of each file", value = "", placeholder = "{{n}}_{{name}}"),
                                                                       p(class = "text-muted small", "Empty = automatic. E.g. Letter_{{number}}_{{name}}"))
                                               ),
                                               checkboxInput("prueba", "Test mode: first row only", TRUE),
                                               uiOutput("resumen_gen"),
                                               div(class = "d-flex gap-2 flex-wrap",
                                                   actionButton("generar", tagList(icon("wand-magic-sparkles"), " Generate documents"), class = "btn-primary"),
                                                   downloadButton("dl_zip", "Download all (.zip)", class = "btn-outline-primary"),
                                                   downloadButton("dl_uno", "Only the one in the preview", class = "btn-outline-primary")),
                                               verbatimTextOutput("log"),
                                               tableOutput("archivos")
                                             )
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
                               "QR is always optional: a template without QR fields works exactly the same. In a background image use the 'QR (optional)' button."),
                       tags$li("Automatic fields: ", code("{{hoy}}"), " (today's date, written in Spanish) and ", code("{{n}}"), " (row number)."),
                       tags$li("'Save settings' remembers which column goes in each field and the typed values, so you do not repeat it."),
                       tags$li("The 'Visual' preview uses a bundled document viewer; the optional PDF preview needs LibreOffice. Both display the selected row. Quick preview is schematic."),
                       tags$li("PDF from Word also needs LibreOffice. Image certificates do not need it.")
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
