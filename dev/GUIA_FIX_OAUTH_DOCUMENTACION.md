# Reparacion de la documentacion de Chasqui / Google OAuth

Este parche agrega un script de reparacion para una version de Chasqui en la
que el bloque roxygen de `leer_datos()` se edito manualmente. No modifica la
lectura de Google Sheets, la autenticacion ni el resto del editor.

## Aplicacion

En Git Bash, desde la raiz de `chasqui`:

```bash
git -c core.whitespace=cr-at-eol apply --check Chasqui_Fase8_Fix_OAuth_Documentacion.patch
git -c core.whitespace=cr-at-eol apply Chasqui_Fase8_Fix_OAuth_Documentacion.patch
```

En RStudio, con el proyecto abierto:

```r
source("dev/FIX_OAUTH_DOCUMENTACION.R")
devtools::document()
devtools::test()
devtools::check()
```

El script reconstruye solo el primer bloque de documentacion en `R/datos.R`,
que se utiliza para crear `man/leer_datos.Rd`. Roxygen generara las entradas
`importFrom(callr,r_bg)` e `importFrom(gargle,token_fetch)` en `NAMESPACE`.

**Precaucion:** `git diff --check` debe estar limpio. Revisa las diferencias
antes de crear un commit. Si la cabecera de `R/datos.R` no coincide con lo
esperado, el script se detiene sin modificarlo.

**Nota:** este parche se preparo con la estructura conocida del proyecto y
las capturas del error. El ultimo ZIP disponible es anterior a Google OAuth;
por eso la reparacion comprueba el contenido de `R/datos.R` en vez de asumir
un bloque exacto para `git apply`.
