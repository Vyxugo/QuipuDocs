# Fase 7 — Entrega 3: validación de pruebas e identidad Quipu

Base: ZIP acumulativo Fase 7, Entrega 2 (Pages).

## Cambios

- Los cuatro recursos web cambian a `quipu.css`, `quipu.js`, `quipu-pdf.js` y `quipu-studio.js`; referencias de Shiny, JS y tests actualizadas.
- El Apps Script experimental no utilizado en la UI pasa a `quipu_cell_images.gs`. Sus nombres de funciones desplegadas siguen intactos.
- `pkgdown`, ayuda de navegación y documentación activa apuntan al repositorio actual de Quipu; se actualizan las dos pruebas antiguas de Fase 5 que asumían lo contrario.
- Las preferencias de Word COM/LibreOffice retiradas NO se reintroducen. La prueba valida que no se carga el directorio de configuración PDF legado.
- Exportaciones JSON adoptan nombres Quipu, sin alterar el formato de los archivos.
- Se modernizan los nombres de dos archivos de pruebas y el validador histórico de Fase 1. Se actualiza también una prueba JavaScript del visor PDF, antes obsoleta.

## Compatibilidad que se conserva deliberadamente

- `chasqui()` y `chasqui_ejemplos()` siguen exportadas; los archivos `man/chasqui.Rd` y `man/chasqui_ejemplos.Rd` son su ayuda legítima. Eliminarlos rompería la API antigua.
- Los IDs Shiny, mensajes `chasqui_*`, atributos de imágenes, nombres internos del DOCX y funciones del Apps Script desplegado se mantienen para evitar cambios de protocolo sin migración.
- `tools::R_user_dir("chasqui", which = "data")` se conserva para recuperar las autorizaciones de Google existentes. Los tokens NO están incluidos en el ZIP.
- Los documentos `dev/FASE*.md` anteriores y sus manifiestos de entregas previas permanecen como registros históricos.

## Validación en Windows / RStudio

```r
pkgload::load_all(".")
testthat::test_local(".")
source("dev/VALIDAR_FASE6_FASE7.R")
```

Comprobar navegación, vista previa PDF, editor Certificate, Google Sheets y exportación de ZIP.

**Importante:** el archivo ZIP fue inspeccionado y revisado mediante verificaciones estáticas. Los tests de R deben ejecutarse en RStudio porque no hay ejecutable de R en el entorno de elaboración.

## Archivos actualizados

- `R/imagenes_remotas.R`
- `R/qr_generacion.R`
- `dev/FASE5_SHEETS.md`
- `NEWS.md`
- `dev/VALIDAR_FASE1.R`
- `inst/app/google-auth.R`
- `inst/app/modulos/servidor/certificados_objetos.R`
- `inst/app/modulos/servidor/configuracion_documentos.R`
- `inst/app/ui.R`
- `inst/app/www/quipu-pdf.js [rename from chasqui-pdf.js]`
- `inst/app/www/quipu-studio.js`
- `inst/app/www/quipu-studio.js [rename from chasqui-studio.js]`
- `inst/app/www/quipu.css [rename from chasqui.css]`
- `inst/app/www/quipu.js`
- `inst/app/www/quipu.js [rename from chasqui.js]`
- `inst/apps_script/quipu_cell_images.gs [rename from chasqui_cell_images.gs]`
- `man/generar_qr.Rd`
- `pkgdown/_pkgdown.yml`
- `tests/js/test-word-preview.cjs`
- `tests/testthat/test-entrypoint-quipu-legacy.R [rename from tests/testthat/test-entrypoint-chasqui.R]`
- `tests/testthat/test-fase5-entrega1.R`
- `tests/testthat/test-fase5-entrega2.R`
- `tests/testthat/test-fase6-ajuste-alturas.R`
- `tests/testthat/test-fase6-data-scroll.R`
- `tests/testthat/test-fase6-entrega1.R`
- `tests/testthat/test-fase6-entrega2.R`
- `tests/testthat/test-fase6-entrega3.R`
- `tests/testthat/test-fase6-entrega4-fondo.R`
- `tests/testthat/test-fase6-entrega4.R`
- `tests/testthat/test-fase6-entrega5-alineacion.R`
- `tests/testthat/test-fase6-entrega5.R`
- `tests/testthat/test-fase6-entrega6-help.R`
- `tests/testthat/test-fase6-entrega8.R`
- `tests/testthat/test-fase6-entrega9.R`
- `tests/testthat/test-fase6-scrollbars-internos.R`
- `tests/testthat/test-fase6-toolbar-alineada.R`
- `tests/testthat/test-fase6-visor-pdf-persistente.R`
- `tests/testthat/test-fase7-entrega3-identidad.R`
- `tests/testthat/test-package-installation.R`
- `tests/testthat/test-phase8-data-import-ui.R`
- `tests/testthat/test-phase8-data-sync.R`
- `tests/testthat/test-phase8-resize-box.R`
- `tests/testthat/test-phase8-selection-format-export.R`
- `tests/testthat/test-phase8-source-dropdown.R`
- `tests/testthat/test-phase8-source-integrity.R`
- `tests/testthat/test-phase8-workspace-performance.R`
- `tests/testthat/test-phase8-workspace-zoom-justify.R`
- `tests/testthat/test-phase9-word-studio-ui.R`
- `tests/testthat/test-quipu-core.R [rename from tests/testthat/test-chasqui.R]`
