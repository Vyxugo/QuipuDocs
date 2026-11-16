# Quipu — Fase 6, Entrega 3

## Alcance

Base de trabajo: `quipu.zip` recibido del usuario, con `quipu.png` y 50 iconos SVG.

- Se ha cambiado la referencia del logo del encabezado y favicon a `inst/app/www/quipu.png`.
- Se utilizan SVG de `inst/app/www/iconos/` como máscaras CSS (`currentColor`) en el módulo DATA.
- Se reorganiza visualmente la selección de fuentes Excel/CSV, Google Sheets, texto pegado y tabla manual.
- `fileInput("archivo")` conserva su ID. Se oculta su campo de nombre duplicado, se muestra el progreso durante el envío y un estado discreto cuando Shiny confirma la carga del archivo. La tabla solo aparece cargada al pulsar **Load data**.
- Google Sheets conserva su modelo de autorización local; el mensaje sobre imágenes indica que se requieren URLs directas seguras (HTTPS).
- La tabla mantiene sus IDs, el desplazamiento horizontal, las imágenes incrustadas y el botón para continuar hacia el editor.
- Se corrigen pruebas antiguas que buscaban logos SVG eliminados por el usuario.

## Lo que no cambia

- No se implementa la selección automática de hojas por nombre (prevista para 6.4).
- No se cambian `leer_datos()`, el inicio de sesión de Google, los motores PDF, Word ni el editor de certificados.
- No se cambian los contratos de Shiny o JavaScript y se conservan los archivos `chasqui.css` y `chasqui.js`.
- La carpeta `docs/` permanece vacía y reservada para la página web de Quipu.
- Los archivos locales de RStudio (`.RData`, `.Rhistory`, `.Rproj.user/`) quedan fuera de la entrega.

## Verificación en RStudio

```r
pkgload::load_all(".")
testthat::test_local(".")
quipu()
```

Verificar el módulo DATA con Excel, Google Sheets, Paste y Manual. Confirmar que el estado del archivo se oculta cuando no hay archivo y que la barra de carga no permanece visible tras completar el envío. Probar los anchos de escritorio y móvil, la tabla y el botón de continuar. Confirmar la previsualización de Word y los certificados.
