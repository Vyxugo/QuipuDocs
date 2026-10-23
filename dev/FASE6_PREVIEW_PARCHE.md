# Fase 6: parche local de bordes y previsualización dinámica

Base: ZIP de Chasqui v0.3.0.9003, rama `develop`, con cambios aún no confirmados.
No sustituir el ZIP completo por una copia basada en el último commit de Git:
este parche se generó contra los **archivos exactos del ZIP**.

## Características

- `Render as = Image` dentro de las figuras DrawingML/VML: sin contorno por
  defecto. `Preserve shape border` conserva el contorno original por marcador.
- Las imágenes fijas, las figuras sin marcador dinámico y los QR siguen usando
  sus reglas previas. `Fit/Fill` y el tamaño fuera de figuras permanecen.
- Quick preview conserva `{{campo}}` cuando su fuente es manual y permanece
  vacía. Esto es distinto de una **celda vacía asignada a una columna**.
- Vista DOCX multipágina **experimental**, solo cuando están instaladas
  localmente las bibliotecas `docx-preview` y `JSZip`. Es un visor basado en
  navegador: puede diferir de Word, especialmente en formas de dibujo.
- Vista PDF completa cuando LibreOffice está disponible. Usa el visor PDF
  incorporado en el navegador; la ventana interna de RStudio puede limitarlo.
- Un único DOCX temporal por estado de la plantilla/mapeo/fila. El visor no
  participa en la generación normal; los temporales se limpian al cerrar sesión.

## Instalación de las bibliotecas del visor

El parche no incluye los ejecutables JS de terceros. Tras aplicar el parche
con conexión a internet y antes de instalar el paquete, ejecutar **en la raíz
local del proyecto**:

```r
source("dev/INSTALAR_VISOR_DOCX.R")
devtools::load_all()
chasqui::chasqui()
```

Para instalar para otras sesiones:

```r
devtools::install()
```

El script descarga versiones fijadas `jszip@3.10.1` y
`docx-preview@0.4.1` dentro de `inst/app/www/vendor/`. Revisar las licencias
Apache-2.0/MIT al distribuir un paquete que incluya los archivos vendorizados.
No se envían documentos a la CDN; los recursos JS se usan localmente.
No confundir el script de instalación de assets con un requisito del usuario
final cuando el paquete distribuido ya los incluye.

**Sin recursos JS**, Quick preview continúa disponible y la vista PDF, cuando
haya LibreOffice, también. El selector DOCX no se muestra hasta que los
recursos estén presentes en la instalación.

## Pruebas obligatorias antes de declarar cerrada la fase

```r
devtools::load_all()
devtools::test()
devtools::check()
```

En Chrome o Edge (no depender de la ventana interna de RStudio):

1. Cargar la plantilla de dos páginas del oficio y los datos de ejemplo.
2. Probar una columna Text, otra QR y otra Image, cambiando la fila 1→2.
3. Dejar vacío un campo manual: debe verse `{{campo}}` en Quick y DOCX.
4. Configurar un campo Image en una figura y alternar Fit/Fill y
   `Preserve shape border`; abrir el DOCX real en Word y contrastar geometría.
5. Verificar membrete, imágenes fijas, encabezados, pies y página 2.
6. Alternar Quick / Visual / PDF sin que cambie el DOCX exportado.
7. Probar sin LibreOffice, sin assets del visor y con recurso de imagen faltante.
8. Crear lote de cuatro registros y comprobar que ningún DOCX cambió
   inesperadamente. Comprobar que los QR siguen siendo escaneables.

**Cierre:** no completar un commit ni publicar hasta pasar las pruebas,
confirmar la fidelidad suficiente del visor y validar en Microsoft Word.

### Advertencias conocidas

- `docx-preview` no garantiza la representación completa de las formas
  DrawingML ni saltos automáticos. Puede mostrarse contenido distinto al de
  Word, aun cuando el DOCX exportado sea correcto. Si la forma se omite, no
  etiquetar Visual preview como fiel; utilizar PDF o abrir Word.
- Sin LibreOffice la vista PDF no está disponible; no es un error de Chasqui.
- El instalador de assets necesita internet en el equipo de desarrollo.
