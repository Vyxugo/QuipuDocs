# Fase 4, entrega 2: corrección de compatibilidad

## Motivo

En algunas versiones de testthat, `expect_silent()` no acepta el argumento `info`.
Por ello fallaba la prueba `test-fase4-entrega2.R` aunque el paquete cargaba y las
restantes comprobaciones de la suite pasaban.

## Modificaciones

- `tests/testthat/test-fase4-entrega2.R`: se mantiene `expect_silent(parse(archivo))`
  sin `info`, conservando la comprobación de sintaxis de los módulos.
- `R/entrada_aplicacion.R`: la función pública `chasqui()` abre ahora
  automáticamente el navegador predeterminado con `launch.browser = TRUE`.
- `man/chasqui.Rd`: documentación de la nueva opción explícita.
- `tests/testthat/test-entrypoint-chasqui.R`: prueba de regresión para la opción
  predeterminada y la llamada sin iniciar el servidor.

No se modificaron los módulos Shiny, los PDF, la identidad visual ni el nombre del paquete.

## Verificación en RStudio

```r
pkgload::load_all(".")
testthat::test_local(".")
chasqui()
```

Para impedir que se abra el navegador:

```r
chasqui(launch.browser = FALSE)
```

El comportamiento de navegador externo se aplica a `chasqui()` como función
pública. No cambia el botón **Run App** de RStudio si se usa directamente.

La validación funcional requiere ejecución local en RStudio, donde estén
instaladas las dependencias de Quipu.
