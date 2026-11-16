# Fase 7 — Entrega 4: visor PDF y limpieza final de nombres

Base: `quipu_fase7_entrega3_completa_validacion_identidad.zip` (entrega completa, no parche aislado).

## Cambios

1. El visor PDF de Word **no se reconstruye** cuando se carga otro DOCX: el contenedor `vista_ui` ya no depende de `rv$plantilla`. La plantilla cambia; el visor permanece.
2. Evita `previous.destroy is not a function` comprobando el método `destroy()` y gestionando su promesa de forma defensiva.
3. Conserva el último PDF visible mientras se prepara la siguiente revisión, sin vaciar el panel por una actualización intermedia.
4. Reenvía la última URL pendiente al volver a montar el visor (cambio Word ↔ Certificate o actualizaciones de Shiny). Evita que un mensaje temprano deje la vista en blanco.
5. Corrige el cálculo de escala inicial: PDF.js calcula el ancho desde el panel contenedor cuando la vista todavía está oculta.
6. Preserva página, posición y zoom entre revisiones cuando el visor PDF.js está disponible; mantiene el visor nativo como alternativa.
7. Evita que el indicador «Updating PDF preview…» quede permanente por una entrada que no generó un documento nuevo. Los fallos reales se comunican sin borrar el documento anterior.
8. Mueve `prueba_dxpdf.R` y `prueba_qr_imagen_dxpdf.R` fuera de la raíz a `dev/validaciones/probar_dxpdf.R` y `dev/validaciones/probar_qr_imagen_dxpdf.R`. Reemplaza rutas absolutas hacia `chasqui/deploy` por recursos de Quipu.
9. Renombra los manuales a `man/quipu_compatibilidad.Rd` y `man/quipu_ejemplos.Rd`, manteniendo **alias funcionales** para `chasqui()` y `chasqui_ejemplos()`.
10. Incorpora la función pública `quipu_ejemplos()`, ajusta ejemplos documentados y conserva las funciones históricas por compatibilidad.
11. Ajusta identificadores de archivos temporales para que lleven prefijo `quipu_`.
12. Agrega pruebas de regresión en R y verificación JavaScript de actualización y remontaje del visor.

## Compatibilidad conservada deliberadamente

- Permanecen los identificadores internos `chasqui_pdf_*`, mensajes Shiny `chasqui_preview_*` y otras claves de protocolo interno: cambiarlos simultáneamente puede romper scripts instalados o tests existentes.
- Las rutas del almacenamiento de OAuth antiguo se mantienen para que los usuarios no pierdan la autorización ya guardada.
- Las notas de fases anteriores no se reescriben: son registro histórico.
- `docs/` sigue dedicada a GitHub Pages.

## Verificación

Desde la raíz del proyecto, en RStudio:

```r
pkgload::load_all(".")
testthat::test_local(".")
quipu()
```

En Template & Generate → Word, cargar dos archivos DOCX consecutivos y verificar que la vista no quede en blanco. Cambiar campos, moverse a página 2, cambiar zoom y comprobar que se conservan. Cambiar a Certificate y volver a Word. Repetir con visor nativo.

PDF.js sigue siendo opcional; el modo sin red puede prepararse una sola vez con `source("dev/instalar_pdfjs_visor.R")` para alojar una copia local. Sin PDF.js, el visor nativo de Chrome puede reiniciar página/zoom al cambiar su archivo `src`: es una limitación del visor del navegador, no de dxpdf.

`dev/validaciones/` y `dev/` se excluyen del paquete instalado y se utilizan solo para desarrollo.

### Alcance de las verificaciones realizadas al construir el ZIP

Se comprobó sintaxis de JS con Node y la vista interactiva con Chromium/Playwright usando una biblioteca PDF simulada que permite provocar el error de `destroy`, cambios de página/zoom y el remontaje del DOM. Esto **no** sustituye a ejecutar el paquete completo en RStudio con dxpdf real, dado que el entorno de elaboración no tiene R instalado.
