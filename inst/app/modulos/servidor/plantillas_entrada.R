# Carga de plantillas Word e imágenes

observeEvent(input$up_docx, {
  ruta <- tryCatch(guardar_archivo_subido(input$up_docx, "docx"), error = function(e) e)
  if (inherits(ruta, "error")) return(aviso(conditionMessage(ruta)))
  poner_plantilla(ruta, "word")
})
observeEvent(input$usar_oficio, { poner_plantilla(ruta_ej("oficio_invitacion.docx"), "word") })
observeEvent(input$up_img, {
  ruta <- tryCatch(guardar_archivo_subido(input$up_img, c("png", "jpg", "jpeg")),
                  error = function(e) e)
  if (inherits(ruta, "error")) return(aviso(conditionMessage(ruta)))
  # Each uploaded background starts with its own layout, never the last one.
  rv$elementos <- list(diseno_imagen("{{name}}", 50, 50, 40,
                                     "#000000", "centro", "serif", TRUE))
  poner_plantilla(ruta, "imagen")
})
observeEvent(input$usar_cert, {
  rv$elementos <- leer_diseno(ruta_ej("certificado_diseno.json"))
  poner_plantilla(ruta_ej("certificado_fondo.png"), "imagen")
})
