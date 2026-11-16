## Fase 7 — Entrega 4 (visor PDF estable y nomenclatura)

- Corregida la gestión del ciclo de vida del visor Word PDF.js y su montaje con Shiny.
- Reintento de previsualización tras cambios de plantilla, conservación de zoom/página y tamaño inicial correcto.
- Scripts de pruebas experimentales trasladados a `dev/validaciones` con rutas de Quipu.
- Manuales renombrados; `quipu_ejemplos()` disponible, alias Chasqui preservados.

# quipu 0.3.0.9004 (Fase 6 Entrega 9 + Fase 7, candidata a validación)

* Fase 7, Entrega 3: identidad de recursos web consolidada en `quipu*.js` y `quipu.css`; navegación y pkgdown actualizados al repositorio Quipu; se corrigen las tres expectativas de pruebas obsoletas detectadas en Windows. La API de compatibilidad `chasqui()` y las credenciales Google existentes se preservan.

* Entrega 9: ajustes de foco visible, adaptación del visor PDF y movimiento reducido.
* El visor PDF mantiene página, zoom y desplazamiento entre revisiones de Word mediante PDF.js.
* Fase 7: DXPDF es el único conversor DOCX a PDF en el núcleo y el servidor. Se retiran el lanzamiento de Word COM, LibreOffice y sus instaladores.
* Se preservan las firmas públicas de las funciones de PDF, con rechazo explícito de motores retirados.
* `docx_a_png()` utiliza PDF DXPDF y luego `pdftoppm` o rasterización PDF de magick.
* Se actualizan README y manuales. El sitio estático de documentación se prepara en `docs/` para GitHub Pages; aún no está publicado.
* Fase 7 / Entrega 2: documentación estática responsive en `docs/`, preparada para GitHub Pages sin publicarla. Se retira el antiguo workflow de pkgdown que podía reemplazar el sitio.
* La suite de R/testthat y la fidelidad visual real están pendientes de validación en Windows.

## Entregas anteriores de la Fase 6 (versión 0.3.0.9004)

* Fase 6, Entrega 8 — parche correctivo de imágenes: se aceptan enlaces
  públicos de archivos de Google Drive (`/file/d/ID/view` o `open?id=ID`).
  Se utilizan descargas HTTPS verificadas y se valida la firma real, el MIME
  y la decodificación antes de reutilizar la imagen en Word, Certificate,
  Preview y exportación. Los archivos privados muestran instrucciones de
  permisos y los lotes omiten únicamente las filas con imágenes inaccesibles.
  Se mantiene `docs/` reservada a GitHub Pages.

* Fase 6, entrega 8: exportador Word/Certificate unificado con panel flotante,
  nombre de ZIP opcional, Test mode desactivado inicialmente y resultado compacto.
  Se elimina el listado visible y la descarga individual duplicada; el enlace
  ZIP se habilita solo después de generar los documentos.
* La exportación PDF por lotes de Word aplica el mismo ajuste DrawingML a QR e
  imágenes dinámicas que la vista previa, sobre copias temporales del DOCX para
  preservar los originales descargables. Se registran fallos por fila.


* Fase 6 — Entrega 6: centro de ayuda renovado con flujo de tres pasos, guías específicas para Word y Certificate, preguntas frecuentes desplegables y solución de problemas; diseño adaptable y sin nuevos canales reactivos.

* Fase 6 — Ajuste DATA: menor separación bajo el encabezado; desplazamiento independiente para Data source y Data preview en escritorio, conservando el scroll de la página en pantallas pequeñas y ventanas bajas.
* Fase 6 — Entrega 4: selección automática de hojas Excel y Google Sheets por nombre, alternativa manual si falla la consulta y encabezado fijo compacto (48 px).

* Migrado el identificador del paquete de R a `quipu` y creado el iniciador público `quipu()`.
* `chasqui()` continúa como función de compatibilidad; las rutas de datos de usuario y los mensajes de Shiny conservan sus identificadores anteriores.
* Fase 4: servidor modularizado, pruebas de regresión incorporadas y mejora de previsualización PDF para QR/imágenes en rectángulos de Word.
* Fase 5 — Entrega 2: documentación, ejemplos y encabezado de pkgdown alineados con el nombre técnico Quipu. Sin cambios de tema CSS ni de motores PDF.
* Validación reportada por el usuario para la Entrega 1 corregida: 1 389 comprobaciones aprobadas, ninguna fallida, y `quipu()` inició Shiny. La Entrega 2 requiere volver a ejecutar las pruebas.

## Historial de Chasqui (se conserva como antecedente)

Las entradas siguientes documentan el desarrollo anterior. Sus nombres y descripciones
históricas no sustituyen la configuración vigente del paquete `quipu`.

* Phase 6 (development): insert PNG/JPEG/WebP image resources in Word via per-field Image rendering; keep existing rectangles, rounded rectangles and ellipses, Fit/Fill framing, inline size, image-only Excel rows, on-demand HTTPS cache, session-safe previews, batch-level errors and Text/QR compatibility. R CMD check pending on Windows.
# chasqui 0.3.0.9003 (development)
* Phase 5 (supported workflow): Google Sheets uses ordinary cell-text HTTPS image URLs via googlesheets4 and the phase-3 image resolver. The Apps Script native CellImage prototype is retained separately but disabled in Shiny, pending future real-account integration tests. No Google Cloud setup is required for users.
* Phase 4 (development): recognize embedded Excel in-cell images by following OOXML value metadata and richData relationships to exact sheet/cell resources; preserve image-only rows; extract verified media on demand. Floating images and IMAGE() network formulas remain unsupported.

* Phase 2 (development): per-field Word `Source` and `Render as` selectors (Text / QR code / Image); Text/QR override independent of names, bounded source inference and JSON persistence. Image insertion implemented in phase 6.

* `chasqui::chasqui()` is the sole public Shiny app launcher. The previous
  launcher name was removed from the exported API; argument behavior
  (`ejecutar`, `...`) remains unchanged.

* Word QR fields now work in document headers and footers, using separate media
  relationships for each OOXML part.
* Supported DrawingML text-box shapes automatically use their configured
  dimensions and retain their anchored placement. Legacy VML square shapes are
  also recognized; rectangular VML shapes report a clear unsupported-case error.
* Existing QR media names and relationship IDs are preserved without collisions.
* The QR quiet zone defaults to four modules.
* Image-to-PDF output is an actual A4 page with the image scaled proportionally.
* Partial Word-to-PDF batch failures are reported per document.
* The existing Word template and its QR fields remain compatible.

# chasqui 0.3.0

* **QR codes**: new function `generar_qr()`. In Word templates, fields named `{{qr}}` or `{{qr_...}}` are
  replaced by a QR image built from the column value (for example, links). They work inside boxes, tables
  and text boxes. Size is set with `qr_tam_cm`.
* In image certificates, `diseno_imagen(tipo = "qr")` draws a QR code (**+ Nuevo QR** button in the app).
* `mapeo_automatico()` assigns the `enlace`, `link` or `url` column to QR fields without their own column.
* The app adapts to the template: every field gets its own card, and a field that fails (for example a QR link)
  no longer stops the other fields from loading. QR controls only appear when the template has QR fields.
* The whole app is now in English, with the look of the Tocapu app of huito (Bootswatch sandstone, cream bar, green titles).
* New website, following the huito website (Bootswatch sandstone, light/dark mode).
* Package messages are now in English.
* New package structure (`pkgdown/_pkgdown.yml`, `NEWS.md`, `vignettes/`, `scripts/`, `.github/`).
* New authors in `DESCRIPTION`.
* First version: Word official documents, image certificates and a Shiny app with live preview.

- Phase 3: on-demand public HTTPS image retrieval (PNG/JPEG/WebP), checked DNS, size and MIME limits, validated redirects, and private temporary cache. Word and certificate image insertion remain future phases.
