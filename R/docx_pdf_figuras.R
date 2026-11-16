# Compatibilidad de figuras dinámicas con motores de previsualización PDF

# Algunas conversiones DOCX/PDF no muestran un relleno a:blipFill dentro
# de wps:wsp, aunque Word pueda conservarlo en el documento exportado.
# Únicamente en la copia temporal de previsualización se sustituye ese
# relleno dinámico por un dibujo DrawingML convencional. El anclaje,
# posición, tamaño y las demás partes del documento permanecen intactos.
.preparar_docx_pdf_figuras <- function(archivo) {
  if (!is.character(archivo) || length(archivo) != 1L || is.na(archivo) ||
      !file.exists(archivo)) {
    stop("No existe el DOCX que se va a previsualizar.", call. = FALSE)
  }
  carpeta <- tempfile("quipu_pdf_figuras_")
  dir.create(carpeta)
  on.exit(unlink(carpeta, recursive = TRUE), add = TRUE)
  zip::unzip(archivo, exdir = carpeta)
  cambios <- 0L

  for (parte in .partes_texto(carpeta)) {
    cambios_parte <- 0L
    xml <- xml2::read_xml(parte)
    dibujos <- xml2::xml_find_all(xml,
      "//a:graphicData[wps:wsp/wps:spPr/a:blipFill/a:blip]", .ns_qr)

    for (dibujo in dibujos) {
      forma <- xml2::xml_find_first(dibujo, "wps:wsp", .ns_qr)
      geometria <- xml2::xml_find_first(forma,
        "wps:spPr/a:prstGeom", .ns_qr)
      # No se cambia la geometría de círculos ni de figuras especiales.
      if (inherits(geometria, "xml_missing") ||
          !identical(xml2::xml_attr(geometria, "prst"), "rect")) next

      blip <- xml2::xml_find_first(forma,
        "wps:spPr/a:blipFill/a:blip", .ns_qr)
      atributos <- xml2::xml_attrs(blip)
      posiciones <- which(grepl("(^|:)embed$", names(atributos)))
      if (length(posiciones) != 1L) next
      relacion <- unname(atributos[[posiciones]])
      # Nunca transformar imágenes estáticas de la plantilla del usuario.
      if (!grepl("^rIdCh(QR|IM)[0-9]+", relacion)) next

      marco <- xml2::xml_find_first(dibujo,
        "ancestor::wp:anchor[1] | ancestor::wp:inline[1]", .ns_qr)
      medidas <- xml2::xml_find_first(marco, "wp:extent", .ns_qr)
      ancho <- suppressWarnings(as.numeric(xml2::xml_attr(medidas, "cx")))
      alto <- suppressWarnings(as.numeric(xml2::xml_attr(medidas, "cy")))
      if (!is.finite(ancho) || !is.finite(alto) || ancho <= 0 || alto <= 0)
        next

      documento <- xml2::xml_find_first(marco, "wp:docPr", .ns_qr)
      id <- suppressWarnings(as.integer(xml2::xml_attr(documento, "id")))
      if (is.na(id) || id < 0L) id <- 0L
      foto <- xml2::read_xml(sprintf(paste0(
        '<pic:pic %s><pic:nvPicPr><pic:cNvPr id="%d" name="Vista PDF"/>',
        '<pic:cNvPicPr/></pic:nvPicPr><pic:blipFill>',
        '<a:blip r:embed="%s"/><a:stretch><a:fillRect/></a:stretch>',
        '</pic:blipFill><pic:spPr><a:xfrm><a:off x="0" y="0"/>',
        '<a:ext cx="%.0f" cy="%.0f"/></a:xfrm>',
        '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>',
        '</pic:spPr></pic:pic>'),
        .ns_qr_xml, id, relacion, ancho, alto))

      # Conservar un borde explícito, cuando la figura original lo tiene.
      linea <- xml2::xml_find_first(forma, "wps:spPr/a:ln", .ns_qr)
      if (!inherits(linea, "xml_missing")) {
        propiedades <- xml2::xml_find_first(foto, "pic:spPr", .ns_qr)
        xml2::xml_add_child(propiedades, linea)
      }

      xml2::xml_remove(xml2::xml_children(dibujo))
      xml2::xml_set_attr(dibujo, "uri",
        "http://schemas.openxmlformats.org/drawingml/2006/picture")
      xml2::xml_add_child(dibujo, foto)
      cambios <- cambios + 1L
      cambios_parte <- cambios_parte + 1L
    }
    if (cambios_parte) xml2::write_xml(xml, parte)
  }

  if (cambios) {
    destino <- tempfile("quipu_pdf_figuras_", fileext = ".docx")
    on.exit(unlink(destino), add = TRUE)
    archivos <- list.files(carpeta, recursive = TRUE, all.files = TRUE,
                           include.dirs = FALSE)
    archivos <- c("[Content_Types].xml",
                  setdiff(archivos, "[Content_Types].xml"))
    zip::zip(destino, files = archivos, root = carpeta, mode = "mirror")
    if (!file.exists(destino) || !isTRUE(file.info(destino)$size > 0) ||
        !isTRUE(file.copy(destino, archivo, overwrite = TRUE))) {
      stop("No se pudo preparar la previsualización PDF.", call. = FALSE)
    }
  }
  invisible(as.integer(cambios))
}
