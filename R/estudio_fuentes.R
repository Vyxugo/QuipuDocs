# State for certificate field sources. A marker has ONE mapping per document;
# several objects can reuse it without duplicating the association.
# Certificate-only suggestions: prefer literal column matches, then a small,
# unambiguous synonym. Word retains its existing mapeo_automatico() rules.
.studio_sugerencias <- function(campos, columnas = character()) {
  sugeridas <- mapeo_automatico(campos, columnas)
  for (campo in campos) {
    if (!identical(sugeridas[[campo]], .MANUAL) ||
        !identical(normalizar_nombre(campo), "participante")) next
    candidatas <- columnas[normalizar_nombre(columnas) == "nombre"]
    if (length(candidatas) == 1L) sugeridas[[campo]] <- candidatas[[1L]]
  }
  sugeridas
}

.studio_fuentes_iniciales <- function(campos, columnas = character(),
                                    actuales = list(), explicitas = character()) {
  campos <- unique(as.character(campos))
  sugeridas <- .studio_sugerencias(campos, columnas)
  permitidas <- c(.MANUAL, "__hoy__", "__fecha__", columnas)
  resultado <- stats::setNames(vector("list", length(campos)), campos)
  for (campo in campos) {
    anterior <- actuales[[campo]]
    if (campo %in% explicitas && is.character(anterior) && length(anterior) == 1L &&
        anterior %in% permitidas) {
      resultado[[campo]] <- anterior
    } else {
      resultado[[campo]] <- sugeridas[[campo]] %||% .MANUAL
    }
  }
  resultado
}

.studio_fuente_valida <- function(campo, fuente, campos, columnas) {
  is.character(campo) && length(campo) == 1L && campo %in% campos &&
    is.character(fuente) && length(fuente) == 1L && !is.na(fuente) &&
    fuente %in% c(.MANUAL, "__hoy__", "__fecha__", columnas)
}

.studio_campos_objeto <- function(elemento) {
  if (!is.list(elemento) || !is.character(elemento$texto)) return(character())
  campos_en_texto(elemento$texto)
}

# A display suggestion must also be the effective rendering source. If the
# initialization observer has not yet populated a newly discovered marker,
# resolve it from the same function used to populate the selector. Explicit
# MANUAL is a real value and is never overridden by a suggestion.
.studio_fuente_efectiva <- function(campo, fuentes = list(), columnas = character()) {
  fuente <- fuentes[[campo]]
  permitidas <- c(.MANUAL, "__hoy__", "__fecha__", columnas)
  if (is.character(fuente) && length(fuente) == 1L &&
      !is.na(fuente) && fuente %in% permitidas) return(fuente)
  sugerida <- .studio_sugerencias(campo, columnas)[[campo]] %||% .MANUAL
  if (is.character(sugerida) && length(sugerida) == 1L &&
      !is.na(sugerida) && sugerida %in% permitidas) sugerida else .MANUAL
}
