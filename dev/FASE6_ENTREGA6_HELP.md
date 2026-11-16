# Quipu — Fase 6, Entrega 6: rediseño del módulo HELP

## Objetivo

Convertir la ayuda antigua (lista única de instrucciones) en una página navegable,
legible y adaptada a escritorio y pantallas estrechas. Esta entrega **no** cambia
funciones R, generación documental, lógica de Shiny ni el flujo de importación.
Se aplica sobre `quipu_fase6_entrega5_parche_tablas_certificado_corregido.zip`.

## Cambios

- Encabezado «Help center» con descripción breve del flujo general.
- Accesos rápidos internos a Quick start, Templates, FAQ y Troubleshooting.
- Tres pasos para importar datos, seleccionar plantilla y revisar/exportar.
- Instrucciones separadas para Word y Certificate.
- Preguntas expandibles mediante `details` y `summary` nativos; sin JS adicional.
- Indicaciones realistas de Google Sheets, imágenes HTTPS, campos automáticos,
  conversión PDF, Test mode y el ZIP del lote.
- Iconos Lucide SVG locales (los existentes en `inst/app/www/iconos`).
- Diseño fluido 3/2/1 columnas según el tamaño de la ventana; foco visible,
  navegación por teclado y adaptación a movimiento reducido.
- Estilos encapsulados bajo `.qp-help-*` para no alterar DATA y los editores.

## Archivos modificados

- `inst/app/ui.R`
- `inst/app/www/chasqui.css`
- `tests/testthat/test-fase6-entrega6-help.R` (nuevo)
- `dev/FASE6_ENTREGA6_HELP.md` (nuevo)

La carpeta `docs/` sigue reservada exclusivamente para GitHub Pages, y la
estructura existente no se utiliza en esta entrega.

## Verificación local

```r
pkgload::load_all(".")
testthat::test_local(".")
quipu()
```

Abrir Help, desplegar las FAQ, seguir los enlaces de navegación y comprobar
que los paneles se adaptan a resoluciones grandes y pequeñas (1600, 1200,
900 y 390 px). Revisar también DATA y el modo Word/Certificate para confirmar
que no hay regresiones visuales.

La batería completa de R/testthat requiere un entorno con R instalado;
las comprobaciones estáticas efectuadas durante la creación no la sustituyen.
