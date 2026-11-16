# Chasqui — Fase 7 del plan actualizado (estabilización / objetos)

**Base:** ZIP del proyecto suministrado el 10 de noviembre de 2026, versión `0.3.0.9003`, HEAD `6558dde` con cambios locales de certificados incorporados.

## Alcance de este parche

- Añade `id` al final de la firma de `diseno_imagen()`; no modifica los argumentos posicionales antiguos.
- Asigna identificadores individuales y estables a Text, QR e Image.
- Conserva IDs en JSON de diseños y de configuración. Los JSON antiguos se migran al abrirlos, sin intervención manual.
- Repara IDs duplicados/ausentes en documentos importados.
- Cambia la selección Shiny para que use IDs, en lugar de los índices de la lista; minimiza refrescos del selector cuando solo cambian atributos.
- Agrega **Duplicate selected** y mantiene **Remove selected**.
- Inserta el marcador en un objeto Text existente; para QR/Image reemplaza el campo actual porque esos objetos representan una única fuente.
- No cambia la lógica de composición final en `magick`, ni los cálculos de QR, Fit/Fill, Word o generación por lotes.

## Lo que NO incorpora todavía

- No integra Konva.js, selección mediante clic sobre cada objeto, arrastre ni tiradores de tamaño; esos trabajos son de la fase 8.
- No elimina el redibujado de la previsualización por `magick`; el problema del parpadeo se abordará al integrar el lienzo JavaScript de fase 8.
- No añade todavía capas avanzadas, deshacer/rehacer ni herramientas de alineación (fase 9).

## Validación local (RStudio)

Después de `git apply --check` y `git apply`:

```r
devtools::load_all()
devtools::test(filter = "phase7-editor-objects")
devtools::test()
devtools::document()
devtools::check()
```

Abrir `chasqui::chasqui()` y cargar una imagen JPG/PNG. Crear dos Text, dos QR y dos Image. Seleccionar cualquiera, cambiar su tamaño y confirmar que solo ese objeto cambia. Duplicar un Image y editar su Fit/Fill sin afectar el original. Eliminar un objeto del centro y confirmar que los restantes no cambian de selección ni dimensiones. Guardar el diseño JSON, abrirlo nuevamente y repetir. Exportar PNG/PDF y comparar con una versión previa del certificado. Repetir pruebas de Word para asegurar ausencia de regresiones.

**No hacer commit ni push hasta que pasen pruebas y comprobaciones manuales.**
