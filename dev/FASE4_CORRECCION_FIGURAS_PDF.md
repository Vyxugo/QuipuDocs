# Corrección de figuras con QR o imagen en previsualización PDF

Base: `quipu_fase4_entrega6_corregida.zip` (1347 pruebas aprobadas por el usuario).

- El DOCX de exportación conserva su estructura y figuras.
- Solo la copia temporal de previsualización transforma imágenes dinámicas colocadas como relleno de figuras rectangulares DrawingML a imágenes estándar `pic:pic` dentro del mismo anclaje.
- Se conservan las posiciones y dimensiones `wp:extent`, los identificadores de relación y el fallback VML; las figuras no rectangulares quedan intactas.
- Las figuras e imágenes decorativas de la plantilla no se transforman.
- Se añadieron pruebas con una plantilla real que contiene `{{qr_enlace}}` dentro de un rectángulo, y otra con imágenes en figuras.

## Validación pendiente en Windows

Ejecutar `pkgload::load_all('.')`, `testthat::test_local('.')` y `chasqui()`.
Seleccionar la plantilla con la figura azul, asignar el campo `qr_enlace` a la columna `enlace`, marcarlo como QR y comprobar que aparece en el PDF; verificar también una imagen en rectángulo y los DOCX exportados.

Limitación: el ajuste es para figuras rectangulares DrawingML. La fidelidad de figuras elípticas, redondeadas y motores DXPDF todavía necesita comprobación individual.
