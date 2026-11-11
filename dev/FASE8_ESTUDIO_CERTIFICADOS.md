# Fase 8 — Certificate studio (primera integración)

Base: Chasqui 0.3.0.9003, sobre la fase 7 con IDs estables de objetos.

## Alcance

- Barra superior compacta, panel lateral izquierdo desplazable y lienzo central amplio.
- Edición de certificados PNG/JPG sin modificar el motor Word.
- Cada objeto Text, QR o Image mantiene sus propiedades y su ID persistente.
- Selección directamente sobre el lienzo; arrastre y redimensionamiento por las esquinas.
- El panel de propiedades controla contenido, columna de origen, posición, tamaño y apariencia.
- Edit reproduce valores de la fila seleccionada; Preview utiliza `renderizar_imagen()`
  para mostrar el resultado exacto del motor exportador de Chasqui.
- Las imágenes de Excel incrustadas y los QR se resuelven mediante las funciones
  existentes en R y se envían al navegador como PNG limitados de sesión.
- Los controles de arrastre actualizan la vista sin repintar el certificado con R
  en cada evento de movimiento. En `pointerup` se guardan posiciones y dimensiones.
- El sistema de exportación PNG/PDF y el guardado JSON permanecen en R.

## Dependencias

No se introducen bibliotecas JavaScript externas ni CDN. El primer lienzo utiliza
JavaScript nativo y CSS incluidos en `inst/app/www/chasqui-studio.js`.
La fase posterior puede sustituir su implementación gráfica por Konva.js tras
pruebas de compatibilidad, manteniendo el contrato `studio_action`.

## Contrato de eventos

R envía `chasqui_studio_render` con fondo, objetos y selección. JS envía
`studio_action` (`select`, `move`, `resize`) con el ID estable. R valida
los tipos y rangos antes de actualizar únicamente el objeto correspondiente.

## Comportamiento de los campos

- **Add Text / Image / QR** crea un objeto, no agrega una columna a Excel.
- **Use field** reemplaza el contenido del objeto con un marcador `{{campo}}`.
- **Append field** permite texto compuesto y tiene efecto solo en Text.
- **Value from** relaciona un marcador individual con una columna, valor manual o fecha.
- **Data connections** presenta la lista completa de marcadores y relaciones.
- Eliminar un objeto no borra datos de la hoja de cálculo.

## Límites conocidos de esta iteración

1. El modo Edit utiliza tipografías HTML, por lo que la composición de líneas y
   algunas fuentes pueden diferir del exportador Magick. Preview es la referencia
   de exportación y debe verificarse antes de generar documentos masivos.
2. Para textos, arrastrar una esquina ajusta el tamaño de fuente y no modifica
   selectivamente caracteres dentro del mismo bloque de texto.
3. No hay historial Undo/Redo ni guías de alineación: se abordarán en la etapa
   avanzada del editor.
4. PNG/JPG es un fondo rasterizado: no puede editarse texto preexistente dentro
   de sus píxeles. La edición de objetos nativos de PPTX corresponde a fase 11.
5. La exportación conserva los formatos soportados actualmente (PNG/PDF); JPG
   como salida se implementará cuando se valide.

## Validación manual

1. Cargar el ejemplo de certificados y una base Excel con imágenes incrustadas.
2. Crear tres Text distintos, seleccionarlos por clic y cambiar fuente, negrita,
   color, tamaño y posición, verificando independencia.
3. Arrastrar un texto y redimensionarlo con las esquinas.
4. Crear un QR y una Image; probar sus tamaños y Fit/Fill.
5. Cambiar Row y confirmar que Text/QR/Image muestran la fila correcta.
6. Alternar Edit y Preview y comparar la composición.
7. Guardar el JSON, recargarlo y verificar posiciones, IDs y propiedades.
8. Generar PNG/PDF y comparar con Preview, después probar un lote.
9. Repetir una generación de Word para verificar ausencia de regresión.
10. Ejecutar `devtools::test()` y `devtools::check()`; realizar commit solo si
    todos los resultados son satisfactorios.

## Seguridad

Los medios de Excel y HTTPS se resuelven con los validadores anteriores.
Los assets se entregan a la sesión como datos PNG sin exponer carpetas temporales.
Ningún documento se transmite a servicios externos de previsualización.
