# Fase 4 — Entrega 3: modularización conservadora

## Versión de referencia

Se parte exactamente de `quipu_fase4_entrega2_corregida.zip`. Esta es la versión
que el usuario comprobó visualmente y de la que conserva su respaldo ZIP.

## Modificaciones

Se han extraído cinco grupos contiguos de expresiones desde `inst/app/server.R`
a `inst/app/modulos/servidor/`. Se siguen evaluando por medio de
`cargar_modulo_servidor()` en el entorno de la misma sesión Shiny y en el
mismo orden en el que figuraban originalmente:

1. `campos_renderizado.R`: detección inicial del tipo de campo y preferencias de imagen.
2. `certificados_objetos.R`: altas, duplicación, eliminación, inserción y diseño JSON.
3. `previsualizacion_valores.R`: fila y valores para la previsualización.
4. `opciones_qr_word.R`: formatos y controles para QR dentro de plantillas Word.
5. `resumen_generacion.R`: número de documentos y mensaje de generación.

Solo se han cambiado los nombres de dos símbolos privados:
`agregar_elemento` → `agregar_elemento_certificado` y
`n_docs` → `cantidad_documentos`, actualizando sus usos dentro del mismo módulo.
No cambia ninguna función exportada ni identificador de los controles Shiny.

## Límites deliberados

- No se cambian Word, LibreOffice ni DXPDF; esas modificaciones quedan para su fase.
- No se cambia el nombre del paquete `chasqui` ni los colores o textos de la interfaz.
- No se trasladan autenticación Google, motor PDF o sincronización del lienzo;
  son áreas delicadas cuyos tests verifican incluso instrucciones y orden del servidor.
- No se editan las pruebas anteriores para forzar su aprobación.
- La opción `launch.browser = TRUE` permanece como valor predeterminado,
  por lo que se abre el navegador habitual del sistema, no uno específico.

## Verificación local de esta entrega

- Integridad de ZIP y comparación de archivos: por verificar al empaquetar.
- Comparación de reconstrucción de segmentos: verificada durante la construcción.
- `testthat::test_local('.')`: pendiente en Windows, donde está instalado R.
- Carga de plantillas, QR, certificados y exportación: pendiente de validación manual.

## Validación solicitada en RStudio

```r
pkgload::load_all(".")
testthat::test_local(".")
chasqui()
```

Probar un documento Word de dos páginas con QR e imagen, editar y guardar
un certificado y comprobar las descargas. Si aparece un error, conservar
el resultado completo para reproducirlo sin perder el respaldo de la Entrega 2.
