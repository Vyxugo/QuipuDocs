# Quipu — Fase 6, Entrega 4

## Objetivo

Detectar las pestañas de Excel y Google Sheets por nombre y mantener fijo el encabezado de Quipu con una altura objetivo de 48 px en escritorio.

## Comportamiento

- Excel (`xlsx`, `xls`, `xlsm`): al cargar el archivo se leen los nombres de las hojas y se muestra un selector. Una copia temporal permite detectar la extensión de los archivos que Shiny guarda sin sufijo.
- CSV y TSV: no se solicita hoja porque son archivos de una tabla.
- Google Sheets: tras ingresar una URL completa se consultan los nombres de las pestañas; se utiliza primero la autorización local guardada, cuando existe, o el acceso público. La búsqueda comienza después de una pausa de 800 ms para evitar consultas en cada pulsación.
- Si falla la consulta de metadatos, se mantiene la opción de escribir nombre o número manualmente. Para Google hay un botón de actualización.
- Los nombres numéricos de hoja (como `1` o `2026`) se conservan como cadenas al seleccionar una hoja detectada.
- Las funciones de lectura siguen usando `leer_datos()` y `ch_google_read_auto()`. No se alteraron las exportaciones ni los motores de documentos.
- El encabezado es sticky, de 48 px como objetivo en escritorio, y conserva altura natural al desplegar el menú en móvil. Los paneles sticky quedan debajo del encabezado.

## Prueba en Windows

```r
pkgload::load_all(".")
testthat::test_local(".")
quipu()
```

Comprobar Excel con varias hojas, CSV sin selector, Google público y privado, cambios de URL, cambio de cuenta y navegación con desplazamiento vertical. En pantallas estrechas verificar que los enlaces del menú no queden ocultos. Las pruebas Google con credenciales reales requieren conexión y autorización de la cuenta; no se realizan automáticamente.

`docs/` permanece vacía, reservada a la publicación web de GitHub Pages. Los archivos de pruebas y el catálogo de hojas no guardan credenciales dentro del proyecto.

## Corrección reactiva del selector de hojas

El selector se construye mediante `renderUI()` dentro del servidor y utiliza
`icono_quipu()`. La función se definía inicialmente solo en el entorno de
`ui.R`; ahora el servidor carga los mismos componentes visuales en el entorno
de su sesión antes de ejecutar `hojas_fuentes.R`. Esto elimina el error
`no se pudo encontrar la función "icono_quipu"` al elegir Excel o Google Sheets.
No se modificó la lógica de lectura de datos ni el comportamiento del encabezado.

