# Corrección de pruebas de la Fase 4, Entrega 6

Se actualizó exclusivamente `tests/testthat/test-fase4-entrega2.R` para comprobar
los observadores en los módulos en los que se encuentran después de la
reorganización de la Entrega 6.

- La carga de datos se verifica en `datos_importacion.R`.
- El cálculo reactivo de previsualización de certificados se verifica en
  `previsualizacion_certificados.R`.
- También se verifica que `server.R` cargue ambos módulos.
- Se mantiene la comprobación de `session$registerDataObj()` en `server.R`.

No se alteraron archivos de implementación, interfaz, motores PDF ni API pública.

Comprobación local: integridad del ZIP y presencia de las instrucciones confirmadas
estáticamente. Las pruebas R completas deben ejecutarse con RStudio en Windows.
