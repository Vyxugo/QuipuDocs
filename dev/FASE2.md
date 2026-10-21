# Chasqui — Fase 2 (versión 0.3.0.9002)

## Alcance

Correcciones puntuales del backend de datos y del flujo de descargas. No cambia
el motor OOXML, las funciones QR, el diseño del frontend ni la versión web de
`deploy/` (esta última se actualizará después de estabilizar el paquete local).

### Cambios

- Archivos Excel/CSV subidos con nombres temporales: se respeta el nombre original.
- Word e imágenes subidas: se copian a un archivo temporal con extensión válida.
- Se rechazan colisiones de encabezados después de normalizar nombres.
- Al cargar nuevos datos, ya no se conserva silenciosamente la tabla antigua
  cuando la nueva importación falla.
- Cambiar un fondo de certificado reinicia el diseño asociado a la imagen.
- Cambiar datos, plantilla o parámetros invalida la descarga ZIP anterior.
- Vista previa: no inventa una URL QR si el campo está vacío.
- Descarga individual: `{{n}}` conserva el índice seleccionado.
- El ZIP solo incluye los archivos registrados en el lote actual.
- La generación DOCX por defecto no necesita LibreOffice.
- Los temporales registrados se borran al cerrar la sesión Shiny.

## Pruebas en RStudio

1. Detener Shiny y reiniciar R.
2. `pak::local_install(".", dependencies = NA)` o Build → Install and Restart.
3. Verificar `packageVersion("chasqui")` (debe ser `0.3.0.9002`).
4. `testthat::test_local()` y luego `devtools::check()`.
5. Abrir `chasqui::chasqui()` y verificar los ejemplos de Word y certificados.
6. Subir tu propio Excel y una plantilla Word, comprobar mapeo y documento.
7. Seleccionar la fila 2 o 3, descargar el documento individual y comprobar `{{n}}`.
8. Generar un ZIP, modificar una asignación y verificar que el resultado
   anterior deje de ofrecerse hasta volver a generarlo.

## Pendiente para fases posteriores

- Mejorar lectura y selección de fechas de Excel (una sola lectura con tipos seguros).
- Conversión PDF parcial, QR inteligente dentro de figuras y eficiencia del motor.
- Experiencia visual, traducciones y demo web.

## Limitaciones de la revisión

No se ejecutó R en el entorno de preparación. El parche fue revisado de forma
estática y debe aprobar las pruebas locales antes de realizar el commit.
