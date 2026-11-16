# Quipu: Fase 4 — Entrega 2

## Objetivo

Separar componentes de `inst/app/server.R` por responsabilidad sin modificar los
identificadores Shiny, la API pública, los contratos reactivos ni el motor PDF.

## Extracciones realizadas

- `auxiliares_sesion.R`: helpers de sesión, campos y selección de plantillas.
- `datos_manuales.R`: creación y edición de tablas manuales.
- `plantillas_entrada.R`: carga de plantillas DOCX y fondos de certificado.
- `plantillas_campos.R`: edición y restauración de marcadores DOCX.
- `configuracion_documentos.R`: mapeo final y configuración JSON.
- `descargas_individuales.R`: descarga individual y nombres de archivo.

Cada archivo se evalúa con `sys.source(..., envir = parent.frame())` durante
la ejecución de `server()`. Los observadores y funciones permanecen en el mismo
entorno que antes; se conserva el orden de inicialización original.

## Nombres privados actualizados

- `tabla_vacia()` -> `crear_tabla_manual()`
- `nueva_manual()` -> `actualizar_tabla_manual()`
- `editar()` -> `editar_plantilla_actual()`
- `limpiar_nombre()` -> `normalizar_nombre_descarga()`
- `formato_uno()` -> `formato_descarga_individual()`
- `guardar_subida()` -> `guardar_archivo_subido()`

No se han renombrado funciones exportadas ni nombres de inputs/outputs de Shiny.

## Sin cambios funcionales previstos

- Autenticación Google Sheets, lector de datos y seguridad de tokens.
- Editor de certificados y sincronización con JavaScript.
- Vista previa de documentos, motores Word/LibreOffice/DXPDF y exportación en lotes.
- Etiquetas de la interfaz y marca histórica `chasqui`.
- `DESCRIPTION`, `NAMESPACE`, CSS y JavaScript.

## Validación requerida en Windows

1. `pkgload::load_all(".")`
2. `testthat::test_local(".")`
3. `chasqui()` y comprobación de carga manual, plantilla DOCX, edición de
   campos, exportación individual y guardado/restauración de configuración.
4. Comprobar el editor de certificados y los ejemplos.

No se ejecutaron las pruebas R en el entorno de preparación: R no está
instalado allí. Cualquier fallo debe corregirse antes de continuar la Fase 4.
