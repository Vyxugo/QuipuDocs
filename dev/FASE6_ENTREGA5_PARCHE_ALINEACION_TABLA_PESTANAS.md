# Fase 6 · Entrega 5 — Parche complementario DATA y Certificate

**Base:** `quipu_fase6_entrega5_parche_barra_superior.zip`.

## Correcciones

1. **DATA:** La regla CSS `width:100% !important` imponía su ancho por encima
   de los calculados por DataTables (que usa una tabla independiente para
   encabezado y otra para filas cuando `scrollX=TRUE`). Se elimina `!important`
   y se solicita `columns.adjust()` al inicializar las tablas, alternar
   fuentes visibles, cambiar de pestaña y redimensionar. Se conserva DT y
   el desplazamiento horizontal.
2. **Certificate:** `ch-studio-sidebar` tenía `position:relative` y heredaba
   `top:calc(var(--qp-navbar-height) + 12px)`; por eso el grupo
   **Data / Objects / Properties** quedaba 60px por debajo de la barra de
   formato. El panel ahora utiliza `top:0` en el modo Certificate.

No se modifican funciones R, identificadores Shiny, documentos, otras
pestañas, iconos SVG ni `docs/` (reservado para GitHub Pages).

## Validación en Windows

```r
pkgload::load_all(".")
testthat::test_local(".")
quipu()
```

Abrir DATA con Excel de varias columnas, comprobar encabezado y contenido
al desplazar horizontalmente. Probar también Google Sheets y Manual.
En Certificate, verificar que las tres pestañas del inspector queden debajo
inmediatamente de la barra de formato, tanto antes como después de elegir
un objeto. Alternar Word / Certificate y reducir el ancho de la ventana.
