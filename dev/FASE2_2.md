# Chasqui 0.3.0 — Fase 2.2: Render as por marcador Word

## Alcance

- Se conserva la fase 2.1: `R/content_model.R` y sus 23 pruebas.
- Cada marcador Word tiene `Source` y `Render as` (`Text`, `QR code`, `Image`).
- El tipo depende del contenido detectado mediante un muestreo acotado; el nombre de columna no es obligatorio.
- `qr_*` conserva el tipo QR por defecto en plantillas antiguas, pero ahora puede elegirse `Text`.
- Un marcador arbitrario (p. ej. `{{numero}}`) puede representar QR. Una columna puede reutilizarse en marcadores con tipos diferentes.
- Las configuraciones JSON guardan `render_as`; los JSON anteriores siguen cargando por la regla heredada.
- La previsualización y generación Word reciben los tipos seleccionados. No se modifican los motores de certificados.

## Delimitación consciente

La opción `Image` se muestra para preparar el mapeo, pero la inserción de imágenes Word corresponde a la fase 6; por ahora se informa claramente y se impide generar un documento engañoso. El ajuste geométrico visual pendiente del QR dentro de la figura Word no se modifica.

## Verificación obligatoria en RStudio

```r
devtools::load_all()
devtools::test(filter = "phase2")
devtools::test()
devtools::check()
devtools::install(pkg = ".", dependencies = FALSE, upgrade = FALSE)
chasqui::chasqui()
```

Manual: abrir la plantilla Word, elegir una columna URL para `{{qr_enlace}}` con `Text` y para otro marcador con `QR code`, generar DOCX y abrir en Word. Probar `Image` y verificar el mensaje en inglés en vez de generar un falso recurso. Guardar/cargar JSON y validar persistencia de tipos. Probar el `{{qr_enlace}}` heredado sin cargar configuración.

No ejecutar commit ni push hasta validar.
