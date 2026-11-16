# Fase 6 — Parche: scrollbars internos discretos

Base: `quipu_fase6_parche_scroll_data.zip`.

## Alcance
- DATA: controles de origen y vista previa de tabla (incluye DT horizontal).
- Word: inspector de plantilla/campos/configuración y panel de exportación.
- Certificate: inspector y viewport del lienzo.
- Ventanas modales, log de PDF, barra de formato horizontal y menú móvil.
- Las barras se muestran al desplazar, navegar por teclado o acercar el cursor
  al borde del contenedor. Se ocultan tras 1.25 segundos sin interacción.
- Se conserva el desplazamiento nativo; NO se altera `html`, `body`, el PDF
  embebido, las dimensiones de las tarjetas ni los datos reactivos.

## Validación en R

```r
pkgload::load_all(".")
testthat::test_local(".")
quipu()
```

## Comprobación manual
1. En DATA seleccionar Google Sheets y hacer scroll en `Data source`.
2. En Word visitar `Fields` y `Settings` y desplazar el inspector.
3. En Certificate visitar `Data`, `Objects` y `Properties`.
4. Confirmar que las barras aparecen durante el desplazamiento,
   se esconden al detenerse y no cambian el ancho de los paneles.
5. Probar scroll horizontal en una tabla DATA, exportación, teclado y
   las vistas de 800 px de ancho.
