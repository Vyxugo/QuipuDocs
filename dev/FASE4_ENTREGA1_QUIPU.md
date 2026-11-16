# Quipu — Fase 4, entrega 1

## Alcance

Reorganización del núcleo R por responsabilidades, sin cambiar nombres de funciones,
contratos públicos ni comportamiento del servidor Shiny. Los nuevos archivos
de módulos de interfaz se cargan mediante `source(..., local = TRUE)`.

## Cambios aplicados

- Renombrados 14 archivos de `R/` por dominio (contenidos idénticos).
- Dividido `R/word.R` en lectura/edición DOCX, compatibilidad PDF legado,
  vista rápida y catálogo de documentación roxygen.
- Dividido `R/imagen.R` en diseño y renderización de certificados.
- Dividido `R/image_resources.R` en caché, recursos remotos y dimensiones.
- Extraídos los auxiliares de `inst/app/global.R` y el tema/componentes de
  `inst/app/ui.R` a `inst/app/modulos/`.
- Incorporada una prueba estructural nueva.

## Conservado expresamente

- `DESCRIPTION`, `NAMESPACE`, API pública y nombres de funciones.
- `inst/app/server.R` sin cambios; identidad de los input/output IDs.
- JS, CSS, imágenes, plantillas y pruebas previas sin cambios.
- Motor Word/LibreOffice y DXPDF actuales: NO se sustituyeron en esta entrega.
- `deploy/` histórico y configuración de usuario sin tocar.

## Advertencias

- El paquete todavía se llama internamente `chasqui`; se migrará en fase posterior.
- `integrar_dxpdf.R` es un script histórico que referencia `R/word.R` y no debe
  volver a ejecutarse: este archivo ya se dividió y DXPDF ya estaba integrado.
- Los comentarios antiguos se mantienen por ahora; se simplificarán en la entrega 2.
- Sin R/Rscript en el entorno de construcción: NO se ejecutaron R CMD check,
  testthat ni Shiny. Sí se validó integridad de archivos, inventario de funciones
  y pruebas JavaScript disponibles.

## Pruebas recomendadas en RStudio

```r
install.packages(c("devtools", "testthat")) # solo si aún faltan
pkgload::load_all(".")
chasqui(ejecutar = FALSE)
testthat::test_local(".")
```

Algunas pruebas antiguas tienen expectativas ligadas al motor LibreOffice y
al código fuente monolítico; sus resultados deben revisarse antes de retirar
funciones o marcar la migración como compatible.

## Próxima entrega

Extraer gradualmente el estado y los flujos del `server.R` a módulos Shiny
con contratos de dependencias. Renombrar funciones y comentarios en pasos
pequeños después de asegurar una batería ejecutable en R.
