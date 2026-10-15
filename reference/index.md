# Package index

## Open the app

- [`chasqui_app()`](https://vyxugo.github.io/chasqui/reference/chasqui_app.md)
  : Abre la aplicacion web de Chasqui
- [`chasqui_ejemplos()`](https://vyxugo.github.io/chasqui/reference/chasqui_ejemplos.md)
  : Copia los archivos de ejemplo (oficio Word, certificado, Excel) a
  una carpeta

## Data

- [`leer_datos()`](https://vyxugo.github.io/chasqui/reference/leer_datos.md)
  : Lee los destinatarios desde Excel, CSV o Google Sheets
- [`datos_desde_texto()`](https://vyxugo.github.io/chasqui/reference/datos_desde_texto.md)
  : Convierte una tabla pegada desde Excel o Google Sheets en data.frame
- [`validar_datos()`](https://vyxugo.github.io/chasqui/reference/validar_datos.md)
  : Revisa que los datos tengan las columnas que pide la plantilla
- [`valores_fila()`](https://vyxugo.github.io/chasqui/reference/valores_fila.md)
  : Valores de una fila, listos para insertar en la plantilla
- [`excel_modelo()`](https://vyxugo.github.io/chasqui/reference/excel_modelo.md)
  : Crea un Excel modelo con las columnas que necesita una plantilla

## Fields and mapping

- [`campos_plantilla()`](https://vyxugo.github.io/chasqui/reference/campos_plantilla.md)
  : Campos ... que contiene una plantilla Word

- [`mapeo_automatico()`](https://vyxugo.github.io/chasqui/reference/mapeo_automatico.md)
  : Propone de que columna sale cada campo

- [`mapear_datos()`](https://vyxugo.github.io/chasqui/reference/mapear_datos.md)
  : Aplica el mapeo y devuelve la tabla lista para generar

- [`guardar_config()`](https://vyxugo.github.io/chasqui/reference/guardar_config.md)
  : Guarda el mapeo (y el diseno de textos) para no repetirlo la proxima
  vez

- [`leer_config()`](https://vyxugo.github.io/chasqui/reference/leer_config.md)
  :

  Lee una configuracion guardada con
  [`guardar_config()`](https://vyxugo.github.io/chasqui/reference/guardar_config.md)

- [`editar_campos_docx()`](https://vyxugo.github.io/chasqui/reference/editar_campos_docx.md)
  : Cambia los campos de una plantilla Word: renombrar, quitar o agregar

## QR codes

- [`generar_qr()`](https://vyxugo.github.io/chasqui/reference/generar_qr.md)
  : Genera un codigo QR
- [`es_campo_qr()`](https://vyxugo.github.io/chasqui/reference/es_campo_qr.md)
  : Indica que campos son codigos QR

## Word templates

- [`rellenar_docx()`](https://vyxugo.github.io/chasqui/reference/rellenar_docx.md)
  : Rellena una plantilla Word con los valores de una fila
- [`parrafos_docx()`](https://vyxugo.github.io/chasqui/reference/parrafos_docx.md)
  : Texto de cada parrafo de un Word (cuerpo y tablas, en orden)
- [`vista_html_docx()`](https://vyxugo.github.io/chasqui/reference/vista_html_docx.md)
  : Vista previa rapida (HTML) de un Word ya rellenado
- [`vista_previa_docx()`](https://vyxugo.github.io/chasqui/reference/vista_previa_docx.md)
  : Vista previa exacta de un Word rellenado (imagen de la primera
  pagina)
- [`docx_a_pdf()`](https://vyxugo.github.io/chasqui/reference/docx_a_pdf.md)
  : Convierte archivos Word a PDF con LibreOffice
- [`docx_a_png()`](https://vyxugo.github.io/chasqui/reference/docx_a_png.md)
  : Convierte la primera pagina de un Word a imagen PNG con LibreOffice
- [`buscar_soffice()`](https://vyxugo.github.io/chasqui/reference/buscar_soffice.md)
  : Busca LibreOffice (necesario solo para convertir Word a PDF)

## Image certificates

- [`diseno_imagen()`](https://vyxugo.github.io/chasqui/reference/diseno_imagen.md)
  : Crea un elemento de texto para el diseno de una imagen
- [`guardar_diseno()`](https://vyxugo.github.io/chasqui/reference/guardar_diseno.md)
  : Guarda un diseno (lista de elementos) en un archivo .json
- [`leer_diseno()`](https://vyxugo.github.io/chasqui/reference/leer_diseno.md)
  : Lee un diseno guardado
- [`renderizar_imagen()`](https://vyxugo.github.io/chasqui/reference/renderizar_imagen.md)
  : Dibuja el diseno sobre la imagen de fondo
- [`imagen_a_pdf()`](https://vyxugo.github.io/chasqui/reference/imagen_a_pdf.md)
  : Guarda una imagen magick como PDF de una pagina (sin necesitar
  Ghostscript)

## Generate documents

- [`generar_lote()`](https://vyxugo.github.io/chasqui/reference/generar_lote.md)
  : Genera un documento por cada fila de la tabla
- [`generar_uno()`](https://vyxugo.github.io/chasqui/reference/generar_uno.md)
  : Genera un solo documento a partir de un formulario (lista de
  valores)

## Utilities

- [`fecha_es()`](https://vyxugo.github.io/chasqui/reference/fecha_es.md)
  : Fecha en espanol
- [`normalizar_nombre()`](https://vyxugo.github.io/chasqui/reference/normalizar_nombre.md)
  : Normaliza un nombre de campo o de columna
- [`campos_en_texto()`](https://vyxugo.github.io/chasqui/reference/campos_en_texto.md)
  : Campos ... presentes en un texto
- [`rellenar_texto()`](https://vyxugo.github.io/chasqui/reference/rellenar_texto.md)
  : Reemplaza los campos ... de un texto
