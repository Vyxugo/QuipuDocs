# Chasqui 0.3.0.9003 — Fase 7 (certificados PNG/JPG)

Base del parche: `6558dde` (`develop`, cierre de fase 6).

## Qué cambia

- Se conserva el editor de certificados existente y se añade **Image** a los elementos **Text** y **QR code**.
- Cada elemento sigue referenciando un campo `{{...}}`; la opción **Source** del panel de campos determina si el valor viene de una columna, de una fecha o de un valor manual. El elemento determina **Render as** (Text/QR/Image).
- Las imágenes aceptan URL HTTPS pública, imagen de celda Excel detectada previamente o archivo local cuando una llamada R confiable autoriza rutas locales. En Shiny se prohíben rutas locales arbitrarias.
- Cada Image tiene X/Y en % del fondo, ancho en % del ancho del fondo, alto en % del alto del fondo, y Fit/Fill sin deformación. En modo Fit, el sobrante es transparente.
- QR conserva `tam` existente (lado = `tam * ancho_del_fondo / 1000`), posición centrada y zona de silencio de 4 módulos. Se añade `qr_fondo = white|transparent` por elemento. NO es una medida predeterminada en cm.
- Previsualización y salida PNG/PDF usan `renderizar_imagen()`, con `preview = TRUE` solo en Shiny. En vista previa un campo sin asignar muestra su marcador como guía para QR/Image; una celda asignada pero vacía muestra una guía de valor faltante. Esas guías no se exportan.
- La API directa `generar_lote()` también asocia imágenes de Excel a campos homónimos cuando no se suministró un mapeo explícito.
- Se preservan funciones Word, visor DOCX y modos de QR en figuras Word. No se introducen dependencias nuevas.
- JSON antiguos continúan aceptándose y mantienen los valores `tam`, X/Y, color, fuente y tipo; las nuevas propiedades tienen valores por defecto.
- La generación en lote reutiliza un caché privado de imágenes mientras dura el trabajo, y registra error por fila cuando una fotografía no se puede resolver.

## Instalación del parche (Git Bash en la raíz del proyecto)

1. Confirme `git rev-parse --short HEAD` (esperado `6558dde`) y `git status --short` (sin modificaciones deseadas). Cierre cualquier documento Word temporal abierto.
2. Coloque el archivo `Chasqui_Fase7_Certificados.patch` en la raíz del proyecto.
3. Ejecute `git -c core.whitespace=cr-at-eol apply --check Chasqui_Fase7_Certificados.patch`.
4. Si no hay errores, ejecute `git -c core.whitespace=cr-at-eol apply Chasqui_Fase7_Certificados.patch`.
5. Ejecute `git status --short` y `git diff --check`.
6. En RStudio: `devtools::load_all()`, `devtools::document()`, `devtools::test()`, `devtools::check()`.
7. SOLO si pasa todo y completa la revisión visual, instale mediante `devtools::install(dependencies=FALSE, upgrade=FALSE)`.

## Pruebas visuales manuales imprescindibles

1. **Diseño anterior:** abrir el ejemplo existente de certificado con QR; confirmar que su ubicación, aspecto y tamaño NO cambian.
2. **QR asignado:** cambiar Source a una columna con enlaces y navegar por varias filas; cada QR debe codificar su valor correspondiente. Probar fondo blanco/transparente y comprobar lectura con el móvil.
3. **QR libre:** Source = Type it by hand, contenido vacío; la guía del editor no debe producir un QR falso en el PNG/PDF exportado.
4. **Image Excel:** crear Image con `{{imagen}}` y Source `imagen`, usando la hoja `oficios` de `datos_ejemplo.xlsx`; navegar las 4 filas y contrastar con las imágenes incrustadas de Excel.
5. **Fit / Fill:** utilizar una fotografía apaisada dentro de un recuadro vertical; comparar recorte y proporción, tanto en previsualización como en PNG/PDF.
6. **Independencia:** usar dos Image que apunten a la misma columna con tamaño y ajuste distintos; guardar diseño JSON, recargarlo y comprobar que la configuración no se mezcla.
7. **Error controlado:** usar una URL inválida o celda vacía; comprobar que no aparece la fotografía de la fila anterior y que se notifica o registra el problema.
8. **Lote:** generar PNG, PDF y ZIP para varios registros. Comprobar los archivos y que el diseño fijo del fondo permanece intacto.
9. **Regresión fase 6:** generar un Word real con QR y fotos, abrirlo en Microsoft Word y verificar que Visual preview y la exportación Word siguen funcionando.

## Límites

- El fondo PNG/JPG no tiene figuras editables como Word: el contenedor Image es un rectángulo situado sobre el fondo. No hay máscara circular, rotación ni arrastre con controladores. La posición X/Y sigue ajustándose mediante clic o sliders.
- Google Sheets con imagen nativa CellImage todavía no es compatible; sí se admiten sus URL HTTPS directas válidas.
- Las URL se obtienen a demanda y están sujetas a los controles de HTTPS público, tamaño, MIME, DNS y temporales del normalizador actual.
- La previsualización devuelve el contenido para una fila; no debe descargarse toda la base al abrirla.
- Este parche es un candidato de implementación. Su aprobación requiere R en el equipo de destino y validación manual; no se hacen commits ni push automáticamente.
