# Fase 5 — Entrega 2: documentación y referencias técnicas

**Base utilizada:** `quipu_fase5_entrega1_corregida.zip`.
**Base validada por el usuario:** 1 389 comprobaciones `testthat` sin fallos y
`quipu()` iniciando Shiny.

## Cambios

- Reescrito `README.md` para utilizar `quipu()`, diferenciar carga de desarrollo
  e instalación local y explicar los componentes que conservan identificadores antiguos.
- Incorporado el encabezado de Quipu en `NEWS.md`; el historial de Chasqui queda
  identificado como histórico y no se elimina.
- Cambiado el título de inicio de `pkgdown/_pkgdown.yml` a Quipu. Los enlaces
  externos siguen en la URL histórica, porque no hay confirmación de un nuevo sitio.
- Actualizadas las viñetas de presentación y Word y el ejemplo de URL en la guía QR.
- Actualizada la documentación del método experimental de Google Sheets,
  tanto en el comentario `roxygen2` como en su archivo `.Rd`.
- Corregido `docs/ESTADO_DE_MIGRACION.md` y añadida la lista de referencias
  históricas conservadas por compatibilidad.
- Añadidas pruebas documentales y un manifiesto de los archivos modificados.

## Sin cambios funcionales

No se modifican expresiones ejecutables de los módulos R ni Shiny, JavaScript,
CSS, plantillas DOCX, los motores PDF, NAMESPACE ni los identificadores locales.
La única modificación en un archivo R preexistente es un comentario roxygen
sobre la función experimental de imágenes en Google Sheets.

## Validación pendiente

En RStudio:

```r
pkgload::load_all(".")
testthat::test_local(".")
quipu()
```

Las verificaciones estáticas de integridad del ZIP no sustituyen la ejecución
real de `testthat` ni las comprobaciones de Shiny.
