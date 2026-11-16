# Fase 6 — Parche de distribución vertical

Base: `quipu_fase6_entrega4_sin_subrayado_marca.zip`.

## Ajustes

- DATA: paneles de carga y previsualización del mismo alto en escritorio; el contenido más largo puede seguir ampliando la página.
- HELP: tarjeta con altura mínima adaptable a la ventana, sin una franja crema extensa bajo el contenido.
- Word y certificados: leve aumento del área útil en pantallas amplias, manteniendo las barras y los inspectores independientes.
- Móvil/tableta: no se fuerzan alturas de escritorio; el contenido conserva su desplazamiento normal.
- Se conserva el encabezado fijo de 48 px y su indicador de sección activa; no reaparece el subrayado permanente de la marca.

## Archivos modificados

- `inst/app/ui.R`: clase CSS en la tarjeta HELP.
- `inst/app/www/chasqui.css`: reglas de altura y adaptabilidad.
- `tests/testthat/test-fase6-ajuste-alturas.R`: verificaciones estáticas de regresión.

No se han tocado módulos reactivos, autenticación Google, motores PDF ni recursos de diseño.

## Comprobación en Windows / RStudio

```r
pkgload::load_all(".")
testthat::test_local(".")
quipu()
```

Verificar DATA vacío, DATA con tablas y Google Sheets, HELP, Word con PDF, Certificados con imagen, y distintos tamaños/zoom del navegador. Si un contenido supera la altura visible, debe poder desplazarse sin recortarse.
