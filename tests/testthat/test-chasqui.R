ej <- function(f) system.file("plantillas", f, package = "chasqui")

test_that("los nombres se normalizan", {
  expect_equal(normalizar_nombre("Instituci\u00f3n del Firmante"), "institucion_del_firmante")
  expect_equal(normalizar_nombre(" N\u00daMERO "), "numero")
})

test_that("fecha_es da el formato largo en espanol", {
  expect_equal(fecha_es(as.Date("2026-10-13")), "13 de octubre de 2026")
  expect_equal(fecha_es(as.Date("2026-03-01"), "corto"), "01/03/2026")
})

test_that("rellenar_texto reemplaza campos y deja vacios los que faltan", {
  expect_equal(rellenar_texto("Hola {{Nombre}}, {{cargo}}", list(nombre = "Ana")), "Hola Ana, ")
  expect_equal(campos_en_texto("{{a}} y {{ B c }}"), c("a", "b_c"))
})

test_that("se leen los campos de la plantilla Word", {
  cp <- campos_plantilla(ej("oficio_invitacion.docx"))
  expect_true(all(c("nombre", "cargo", "institucion", "asunto", "fecha", "numero", "expediente") %in% cp))
})

test_that("leer_datos conserva ceros y formatea fechas de Excel", {
  d <- leer_datos(ej("datos_ejemplo.xlsx"), hoja = "oficios")
  expect_equal(nrow(d), 3)
  expect_equal(d$numero[1], "0190")
  expect_equal(d$fecha[1], "13 de octubre de 2026")
})

test_that("validar_datos detecta columnas que faltan", {
  d <- data.frame(nombre = "Ana", check.names = FALSE)
  v <- validar_datos(d, c("nombre", "cargo", "hoy"))
  expect_false(v$ok); expect_equal(v$faltan, "cargo")
})

test_that("rellenar_docx sustituye todo, incluso en el encabezado, y no deja llaves", {
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(ej("oficio_invitacion.docx"),
                list(nombre = "Ana", cargo = "Gerente", institucion = "ACME\nSede Lima", numero = "0007",
                     expediente = "T-99-2026", fecha = "1 de enero de 2026", asunto = "PRUEBA"), salida)
  expect_true(file.exists(salida))
  tmp <- tempfile(); dir.create(tmp); zip::unzip(salida, exdir = tmp)
  xml <- paste(readLines(file.path(tmp, "word", "document.xml"), warn = FALSE), collapse = "")
  hdr <- paste(readLines(file.path(tmp, "word", "header1.xml"), warn = FALSE), collapse = "")
  expect_false(grepl("{{", xml, fixed = TRUE)); expect_false(grepl("{{", hdr, fixed = TRUE))
  expect_true(grepl("0007", xml)); expect_true(grepl("T-99-2026", hdr)); expect_true(grepl("Sede Lima", xml))
})

test_that("generar_lote crea un archivo por fila (imagen)", {
  d <- leer_datos(ej("datos_ejemplo.xlsx"), hoja = "certificados")
  els <- leer_diseno(ej("certificado_diseno.json"))
  out <- tempfile()
  r <- generar_lote(d, ej("certificado_fondo.png"), out, formatos = c("png", "pdf"), elementos = els, comprimir = TRUE)
  expect_equal(nrow(r$errores), 0)
  expect_equal(length(r$archivos), 2 * nrow(d))
  expect_true(file.exists(r$zip))
})

test_that("generar_lote crea un docx por fila (Word)", {
  d <- leer_datos(ej("datos_ejemplo.xlsx"), hoja = "oficios")
  r <- generar_lote(d, ej("oficio_invitacion.docx"), tempfile(), formatos = "docx", patron_nombre = "Oficio_{{numero}}")
  expect_equal(basename(r$archivos), paste0("Oficio_", d$numero, ".docx"))
})

test_that("los nombres de archivo repetidos no se pisan", {
  expect_equal(chasqui:::nombres_unicos(c("a", "a", "b")), c("a", "a_2", "b"))
})

test_that("funciona con carpetas de salida relativas", {
  old <- setwd(tempdir()); on.exit(setwd(old))
  d <- leer_datos(ej("datos_ejemplo.xlsx"), hoja = "oficios")
  r <- generar_lote(d[1, ], ej("oficio_invitacion.docx"), "salida_rel", formatos = "docx", comprimir = TRUE)
  expect_equal(nrow(r$errores), 0)
  expect_true(file.exists(r$zip))
})

test_that("mapear_datos mezcla columnas y valores a mano", {
  d <- data.frame(Nombre = c("Ana", "Luis"), Cargo = c("Gerente", "Jefe"), stringsAsFactors = FALSE)
  cp <- c("nombre", "cargo", "numero")
  m <- list(nombre = list(origen = "columna", valor = "Nombre"),
            cargo = list(origen = "columna", valor = "Cargo"),
            numero = list(origen = "manual", valor = "0190"))
  r <- mapear_datos(d, cp, m)
  expect_equal(nrow(r), 2)
  expect_equal(r$numero, c("0190", "0190"))
  expect_equal(r$nombre, c("Ana", "Luis"))
  # todo a mano = un solo documento
  m2 <- list(nombre = list(origen = "manual", valor = "Z"))
  expect_equal(nrow(mapear_datos(d, "nombre", m2)), 1)
  expect_equal(nrow(mapear_datos(NULL, "nombre", m2)), 1)
})

test_that("mapeo_automatico empareja por nombre normalizado", {
  a <- mapeo_automatico(c("institucion", "otro"), c("Instituci\u00f3n", "x"))
  expect_equal(unname(a["institucion"]), "Instituci\u00f3n")
  expect_equal(unname(a["otro"]), "__manual__")
})

test_that("vista previa HTML resalta los valores", {
  h <- vista_html_docx(ej("oficio_invitacion.docx"), list(nombre = "Ana <P\u00e9rez>", cargo = "Gerente"))
  expect_match(h, "<mark>Ana &lt;P", fixed = TRUE)
  expect_match(h, "class=\"vacio\"", fixed = TRUE)
})

test_that("la configuracion se guarda y se lee", {
  f <- tempfile(fileext = ".json")
  m <- list(nombre = list(origen = "columna", valor = "Nombre"), asunto = list(origen = "manual", valor = "Hola"))
  guardar_config(m, list(diseno_imagen("{{nombre}}")), f)
  c2 <- leer_config(f)
  expect_equal(c2$mapeo$asunto$valor, "Hola")
  expect_equal(c2$elementos[[1]]$texto, "{{nombre}}")
})

test_that("flujo completo con mapeo genera los Word", {
  d <- leer_datos(ej("datos_ejemplo.xlsx"), hoja = "oficios")
  cp <- campos_plantilla(ej("oficio_invitacion.docx"))
  m <- stats::setNames(lapply(cp, function(x) list(origen = "columna", valor = names(d)[normalizar_nombre(names(d)) == x][1])), cp)
  m$asunto <- list(origen = "manual", valor = "ASUNTO FIJO")
  dm <- mapear_datos(d, cp, m)
  r <- generar_lote(dm, ej("oficio_invitacion.docx"), tempfile(), formatos = "docx")
  expect_equal(length(r$archivos), nrow(d))
  expect_equal(nrow(r$errores), 0)
})

test_that("editar_campos_docx renombra, quita y agrega campos", {
  f <- ej("oficio_invitacion.docx")
  out <- tempfile(fileext = ".docx")
  r <- editar_campos_docx(f, out, renombrar = c(fecha = "lugar"), quitar = "expediente")
  expect_true(r$cambios >= 2)
  cp <- campos_plantilla(out)
  expect_true("lugar" %in% cp)
  expect_false("fecha" %in% cp)
  expect_false("expediente" %in% cp)
  # agregar: convierte un texto existente en campo
  out2 <- tempfile(fileext = ".docx")
  r2 <- editar_campos_docx(out, out2, agregar = list(buscar = "Presente.", campo = "saludo"))
  expect_equal(r2$cambios, 1)
  expect_true("saludo" %in% campos_plantilla(out2))
  # el Word editado se sigue rellenando bien
  o3 <- tempfile(fileext = ".docx")
  rellenar_docx(out2, list(lugar = "Lima", saludo = "ATENTAMENTE"), o3)
  expect_true(any(grepl("ATENTAMENTE", parrafos_docx(o3))))
  expect_error(editar_campos_docx(f, tempfile(), agregar = list(buscar = "", campo = "x")))
})

test_that("mapear_datos acepta la fecha de hoy automatica", {
  m <- list(fecha = list(origen = "hoy"))
  r <- mapear_datos(NULL, "fecha", m)
  expect_equal(r$fecha, fecha_es(Sys.Date()))
})

# ---- codigos QR ------------------------------------------------------------------
test_that("es_campo_qr reconoce los campos QR", {
  expect_equal(es_campo_qr(c("qr", "qr_enlace", "QR Web", "enlace", "qrcode")), c(TRUE, TRUE, TRUE, FALSE, FALSE))
})

test_that("generar_qr crea un PNG cuadrado", {
  skip_if_not_installed("qrcode")
  f <- tempfile(fileext = ".png")
  generar_qr("https://vyxugo.github.io/chasqui/", f, tam = 200)
  expect_true(file.exists(f))
  info <- magick::image_info(magick::image_read(f))
  expect_equal(c(info$width, info$height), c(200, 200))
  expect_error(generar_qr("  "), "needs")
})

test_that("mapeo_automatico asigna la columna de enlaces a los campos QR", {
  m <- mapeo_automatico(c("nombre", "qr_enlace"), c("Nombre", "Enlace"))
  expect_equal(unname(m[["qr_enlace"]]), "Enlace")
  m2 <- mapeo_automatico(c("qr_web"), c("nombre"))
  expect_equal(unname(m2[["qr_web"]]), "__manual__")
})

test_that("rellenar_docx cambia {{qr_enlace}} por una imagen", {
  skip_if_not_installed("qrcode")
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(ej("oficio_invitacion.docx"),
                list(nombre = "Ana", qr_enlace = "https://vyxugo.github.io/chasqui/"), salida, qr_tam_cm = 2.5)
  tmp <- tempfile(); dir.create(tmp); zip::unzip(salida, exdir = tmp)
  xml <- paste(readLines(file.path(tmp, "word", "document.xml"), warn = FALSE), collapse = "")
  expect_true(file.exists(file.path(tmp, "word", "media", "chasqui_qr1.png")))
  expect_true(grepl("rIdChQR1", xml, fixed = TRUE))
  expect_false(grepl("@@CHQR", xml, fixed = TRUE))
  expect_false(grepl("qr_enlace", xml, fixed = TRUE))
  rels <- paste(readLines(file.path(tmp, "word", "_rels", "document.xml.rels"), warn = FALSE), collapse = "")
  expect_true(grepl("chasqui_qr1.png", rels, fixed = TRUE))
})

test_that("un QR sin enlace queda vacio y no deja archivos sueltos", {
  salida <- tempfile(fileext = ".docx")
  rellenar_docx(ej("oficio_invitacion.docx"), list(nombre = "Ana", qr_enlace = ""), salida)
  tmp <- tempfile(); dir.create(tmp); zip::unzip(salida, exdir = tmp)
  expect_false(any(grepl("chasqui_qr", list.files(tmp, recursive = TRUE))))
})

test_that("un elemento QR se dibuja sobre la imagen", {
  skip_if_not_installed("qrcode")
  els <- list(diseno_imagen("{{enlace}}", 50, 50, 200, tipo = "qr"))
  img <- renderizar_imagen(ej("certificado_fondo.png"), els, list(enlace = "https://vyxugo.github.io/chasqui/"), ancho_salida = 600)
  expect_s3_class(img, "magick-image")
  expect_equal(leer_diseno(ej("certificado_diseno.json"))[[11]]$tipo, "qr")
})
