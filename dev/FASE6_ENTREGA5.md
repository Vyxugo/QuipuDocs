# Quipu — Fase 6, Entrega 5: plantilla Word y certificado

## Alcance

- Upload del documento Word y del fondo PNG/JPG/JPEG como botón ancho único, sin un campo de nombre de archivo visible.
- Barra nativa de carga visible solo mientras el archivo se está enviando. Mensaje accesible de éxito por 3,5 segundos; se conserva el nombre en el `title` del estado, no en pantalla.
- Se conservan los IDs `up_docx`, `up_img`, `usar_oficio`, `usar_cert`, las rutas de carga y las pruebas previas.
- En Certificate, `Row` y `Fit`/zoom pasan a la derecha de la barra tipográfica, pero fuera del `div` que se deshabilita cuando no hay un texto seleccionado. En pantalla estrecha se ubican en una segunda fila, alineados a la derecha.
- No hay cambios en motores PDF, DOCX, imágenes, exportación, Google Sheets, DATA ni en `docs/` (reservada a Pages).

## Pruebas

```r
pkgload::load_all(".")
testthat::test_local(".")
quipu()
```

En Word, cargar un DOCX y comprobar su vista previa; probar el ejemplo y las pestañas Fields/Settings. En Certificate, cargar un fondo y abrir el ejemplo; verificar que Row y Fit funcionen sin seleccionar un texto, así como la selección y edición tipográfica con un objeto seleccionado. Cambiar ventana a 1600, 1200, 900 y 390 px y asegurar que no se superponen las herramientas. Refrescar recursos web con Ctrl+F5 tras instalar.

**Validación automatizada disponible:** sintaxis JavaScript con Node, verificaciones estructurales y navegador sin conexión a Shiny. La batería de testthat requiere RStudio/R en el equipo usuario.
