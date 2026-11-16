# Tema y componentes reutilizables de la interfaz

tema <- bslib::bs_theme(
  version = 5, bootswatch = "sandstone",
  primary = "#286A8A", success = "#286A8A", info = "#78B8CC",
  warning = "#D6A52C", danger = "#A32929", secondary = "#858585",
  bg = "#FFFFFF", fg = "#211F1C"
)

titulo <- function(icono, texto) bslib::card_header(class = "ch-title", icon(icono), " ", texto)
verde <- function(...) actionButton(..., class = "btn-success rounded-pill btn-sm")


# Iconos Lucide locales: nombre validado y ruta fija bajo www/iconos/.
icono_quipu <- function(nombre) {
  if (!is.character(nombre) || length(nombre) != 1L || is.na(nombre) ||
      !grepl("^[a-z0-9-]+$", nombre)) stop("Nombre de icono no válido.")
  archivo <- system.file("app", "www", "iconos", paste0(nombre, ".svg"),
                         package = "quipu")
  if (!nzchar(archivo)) stop("Icono no disponible: ", nombre)
  tags$span(class = "qp-icon", `aria-hidden` = "true",
            style = paste0("--qp-icon: url('iconos/", nombre, ".svg')"))
}

titulo_quipu <- function(nombre, texto) {
  bslib::card_header(class = "ch-title", icono_quipu(nombre), " ", texto)
}
