# Shared visual components for the Quipu Shiny application.

quipu_theme <- bslib::bs_theme(
  version = 5, bootswatch = "sandstone",
  primary = "#286A8A", success = "#286A8A", info = "#78B8CC",
  warning = "#D6A52C", danger = "#A32929", secondary = "#858585",
  bg = "#FFFFFF", fg = "#211F1C"
)

card_title <- function(icon_name, text) {
  bslib::card_header(class = "qp-title", shiny::icon(icon_name), " ", text)
}

primary_action_button <- function(...) {
  shiny::actionButton(..., class = "btn-success rounded-pill btn-sm")
}

quipu_icon <- function(name) {
  if (!is.character(name) || length(name) != 1L || is.na(name) ||
      !grepl("^[a-z0-9-]+$", name)) {
    QuipuDocs::abort_quipu("errors.icon_name_invalid")
  }
  file <- system.file("app", "www", "icons", paste0(name, ".svg"),
                      package = "QuipuDocs")
  if (!nzchar(file)) {
    QuipuDocs::abort_quipu("errors.icon_unavailable", name)
  }
  shiny::tags$span(
    class = "qp-icon", `aria-hidden` = "true",
    style = paste0("--qp-icon: url('icons/", name, ".svg')")
  )
}

quipu_card_title <- function(name, text) {
  bslib::card_header(class = "qp-title", quipu_icon(name), " ", text)
}
