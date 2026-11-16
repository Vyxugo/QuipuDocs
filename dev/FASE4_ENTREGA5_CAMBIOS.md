# Fase 4 - Entrega 5

## Alcance

Se trasladaron los observadores de presentación de datos a `datos_vista.R` y
los observadores de formato y edición directa de certificados a
`certificados_formato.R`. El traslado respeta la secuencia de inicialización
y el entorno compartido de la sesión Shiny.

Se corrigieron tres comprobaciones estructurales de entregas anteriores que
buscaban instrucciones en `server.R` aunque dichas instrucciones están ahora
en módulos especializados. Se actualizó la prueba de importación de datos para
seguir la nueva distribución de los controles visuales.

No se han modificado `DESCRIPTION`, `NAMESPACE`, CSS, JavaScript ni los
motores de conversión PDF. El identificador del paquete sigue siendo `chasqui`.

## Pendientes de comprobación en Windows

- `pkgload::load_all(".")`
- `testthat::test_local(".")`
- `chasqui()` en el navegador predeterminado
- Comprobar datos de ejemplo, vista previa, edición de texto y certificados

Esta entrega no afirma que las pruebas R hayan pasado: debe validarse en RStudio.
