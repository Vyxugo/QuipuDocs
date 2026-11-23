# Load Word and certificate templates

observeEvent(input$up_docx, {
  ruta <- tryCatch(save_uploaded_file(input$up_docx, "docx"), error = function(e) e)
  if (inherits(ruta, "error")) return(notify_user(ruta))
  set_template(ruta, "word")
})
observeEvent(input$usar_oficio, { set_template(example_file_path("invitation_letter.docx"), "word") })
observeEvent(input$up_img, {
  ruta <- tryCatch(save_uploaded_file(input$up_img, c("png", "jpg", "jpeg")),
                  error = function(e) e)
  if (inherits(ruta, "error")) return(notify_user(ruta))
  # Each uploaded background starts with its own layout, never the last one.
  rv$elementos <- list(new_certificate_element("{{name}}", x = 50, y = 50, size = 40,
                                     color = "#000000", alignment = "center",
                                     font = "serif", bold = TRUE))
  set_template(ruta, "imagen")
})
observeEvent(input$usar_cert, {
  rv$elementos <- read_design(example_file_path("certificate_design.json"))
  set_template(example_file_path("certificate_background.png"), "imagen")
})
