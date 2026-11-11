# Fase 8 — Parche 2: formato y edición directa de texto

## Alcance

- Barra contextual tipo Office para objetos de texto: fuente, tamaño relativo,
  negrita, cursiva, alineación y color. Los controles existentes de QR y Image
  permanecen separados.
- Doble clic sobre texto **100 % manual** para editar dentro del lienzo.
  Enter guarda, Escape cancela y Shift+Enter permite varias líneas.
- Objetos con `{{marcadores}}`, incluso si hay palabras fijas alrededor,
  no se pueden editar directamente sobre la previsualización. Deben editarse
  desde Properties; el origen del dato sigue configurándose en Data/Properties.
- Las operaciones se validan en R por ID y tipo de objeto. No se aceptan HTML,
  marcadores insertados por edición directa ni textos excesivos.
- Se conservan campos, coordenadas, tamaño del cuadro, datos JSON heredados,
  generación PNG/PDF y el motor Word. No se cambian los estilos por carácter:
  la tipografía se aplica al objeto de texto completo.

## Fidelidad y límites

- La barra muestra tamaños relativos al ancho del certificado, **no puntos de Word**.
- Las familias instaladas pueden diferir entre Chrome y el motor ImageMagick;
  compruebe fuentes concretas en Preview y en el PNG/PDF exportado.
- El doble clic afecta al objeto seleccionado, no a todos los objetos que
  comparten una columna. Los elementos vinculados no se alteran directamente.
- No se cambia la estructura JSON de `diseno_imagen()`.

## Pruebas

```r
devtools::load_all()
devtools::test(filter = "phase8-text-format-direct")
devtools::test()
devtools::document()
devtools::check()
```

Validar manualmente en Chrome: título manual, párrafo manual con salto de línea,
texto `{{participante}}`, texto mixto con `{{rol}}`, QR e imagen; guardar/cargar
JSON; crear PNG/PDF y comprobar una plantilla Word.
