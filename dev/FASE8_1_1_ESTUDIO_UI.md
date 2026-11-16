# Chasqui — fase 8.1.1: Studio estable y panel contextual

Base obligatoria: fase 8, parche 1 `Chasqui_Fase8_Parche1_Redimensionar_Cuadros.patch` ya aplicado.

## Alcance

- El editor **PNG/JPG** dispone de pestañas laterales `Objects`, `Properties`, `Data` con scroll propio y divisor ajustable; los elementos conservan su ID y las propiedades existentes.
- El encabezado del Studio ocupa su propia fila, sin `position: sticky` sobre el certificado.
- `Edit` manipula los objetos en el navegador. La imagen exacta `renderizar_imagen()` se calcula solamente al entrar en `Preview` (o al exportar).
- Los mensajes de geometría se confirman mediante `chasqui_studio_ack`: una respuesta anterior al último arrastre no puede restaurar posiciones antiguas.
- La comunicación con el editor actualiza los nodos existentes en lugar de reemplazar todo el lienzo. El zoom `Fit` utiliza el ancho y alto disponibles.
- La tarjeta de exportación existente se presenta como panel accesible con `Export` en certificados; **Word mantiene** la tarjeta en el flujo habitual. No se duplican inputs de exportación.
- No cambia el motor de Word, el formato JSON ni `R/imagen.R`.

## Pendiente / limitaciones

- El cálculo tipográfico del lienzo (Chrome) puede diferir ligeramente del motor de exportación `magick`. Verificar con `Preview` y los archivos finales.
- El doble clic para editar texto manual y la barra de tipografía tipo Office siguen siendo el parche 2.
- La limpieza de rutas heredadas / `deploy/` corresponde al parche 3; no se eliminan aquí.
- Los cambios de fuente y de datos siguen requiriendo que R resuelva el nuevo contenido, pero mover y estirar objetos no genera PNG exactos mientras se está en `Edit`.

## Comprobaciones en Windows

```bash
git status --short
git -c core.whitespace=cr-at-eol apply --check Chasqui_Fase8_Parche1_1_Panel_Rendimiento.patch
git -c core.whitespace=cr-at-eol apply Chasqui_Fase8_Parche1_1_Panel_Rendimiento.patch
git -c core.whitespace=cr-at-eol diff --check
```

```r
devtools::load_all()
devtools::test(filter = "phase8-workspace-performance")
devtools::test(filter = "phase8-resize-box")
devtools::test(filter = "phase8-certificate-studio")
devtools::test()
devtools::document()
devtools::check()
```

Cuando estén aprobadas:

```r
devtools::install(pkg = ".", dependencies = FALSE, upgrade = FALSE)
options(shiny.launch.browser = TRUE)
chasqui::chasqui()
```

En el navegador utilizar Ctrl+F5 si conserva CSS o JavaScript anterior.

## Validación manual antes de aceptar

1. En certificado PNG/JPG, mover y redimensionar varios cuadros seguidos en `Edit`: el texto debe permanecer visible sin oscurecimiento repetitivo.
2. Cambiar entre `Objects`, `Properties` y `Data`; los mismos objetos se mantienen y el panel lateral puede ampliarse desde el divisor. La lista de campos no debe estrecharse hasta volverse ilegible.
3. Desplazarse en el panel izquierdo: el encabezado **no** tapa el lienzo, el certificado permanece a la vista y el panel tiene scroll propio.
4. Seleccionar objetos directamente sobre el certificado. La selección abre `Properties`; se puede seguir eligiendo objetos desde la pestaña `Objects`.
5. Cambiar la fila de la base, así como una asociación de texto, imagen o QR; los datos del lienzo deben actualizarse.
6. Alternar `Edit` / `Preview`: la vista exacta debe aparecer cuando se solicita; comparar posición y saltos de línea con la exportación.
7. Abrir `Export`, generar un PNG/PDF y descargarlo; cerrar el panel. Verificar que funciona sin desplazarse al final de la página.
8. Cambiar a Word y generar un DOCX con su vista previa habitual; la exportación Word debe continuar donde estaba.
9. Abrir un diseño JSON anterior, guardar el nuevo y comprobar que no se altera el formato, ni ID ni propiedades de los objetos.
10. Realizar dos movimientos rápidos consecutivos y exportar; verificar que se guarda la **última** posición.

No realizar `git commit` ni `git push` hasta aprobar pruebas y validación visual.

## Verificación realizada al preparar el parche

- Comprobación inversa de la base frente al parche anterior: correcta.
- Aplicación del parche en un clon de la base y `git diff --check`: correcta.
- `node --check` de `chasqui-studio.js`: correcto.
- Pruebas aisladas con Chromium: pestañas, splitter, elementos conservados durante actualizaciones, barra sin superposición, apertura del panel Export, selección, sincronización de drag y Preview.
- **No hay R disponible en este entorno**: las pruebas `devtools::*` deben ejecutarse en RStudio.
