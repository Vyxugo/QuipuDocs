# Chasqui - Fase 1 (versión de desarrollo)

## Qué cambió

- Aplicación Shiny única en `inst/app/` con `global.R`, `ui.R`, `server.R` y `www/`.
- Ejemplos incluidos en `inst/plantillas/`, accesibles con `system.file()`.
- En la raíz, `global.R`, `ui.R` y `server.R` son enlaces mediante `source()` solo para desarrollo.
- `R/app.R` controla `shiny.maxRequestSize` durante la ejecución local y restaura el valor al finalizar; `ejecutar=FALSE` no cambia opciones.
- El instalador no exige ejecutar `setup.R`: sus dependencias R están declaradas en `DESCRIPTION`.
- `deploy/` queda intacto y fuera del paquete R; la demo web se migrará en una fase posterior.
- Pruebas de recursos, rutas, objeto Shiny y CI multiplataforma.

## Cómo comprobarlo en RStudio

1. Descomprime el ZIP en una carpeta **nueva** (no superponer sobre el proyecto existente).
2. Abre `chasqui.Rproj`.
3. Desde la raíz del proyecto ejecuta en la consola R:

```r
if (!requireNamespace("pak", quietly = TRUE)) install.packages("pak")
pak::local_install(".", dependencies = NA)
chasqui::chasqui(ejecutar = FALSE)
chasqui::chasqui()
```

4. Cierra Shiny y ejecuta:

```r
if (requireNamespace("devtools", quietly = TRUE)) devtools::check()
```

5. Opcionalmente, desde la raíz:

```r
source("dev/VALIDAR_FASE1.R")
```

6. Tras instalar, también puedes usar `shiny::runApp(".")` desde la raíz para desarrollo. Los archivos originales de interfaz y servidor se encuentran ahora en `inst/app/`.

## Criterios de aceptación

- `chasqui::chasqui()` abre desde un directorio cualquiera.
- Botones de ejemplos cargan las cuatro plantillas y la vista previa.
- Se puede generar un DOCX y un certificado de imagen sin LibreOffice.
- La opción `shiny.maxRequestSize` se restaura al detener la ejecución.
- `devtools::check()` termina sin ERROR ni WARNING.

## Qué no se modificó

El motor de Word, QR, PDF, imágenes y lotes se dejó intacto. No se cambió el diseño visual ni la autenticación de Google Sheets. El despliegue web aún utiliza la versión anterior del código.

## Precaución

Esta entrega se revisó estáticamente. Este entorno no incluye R; las pruebas automáticas deben ejecutarse en RStudio o GitHub Actions antes de integrar la rama `develop`.
