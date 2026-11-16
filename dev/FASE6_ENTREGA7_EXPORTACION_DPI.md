# Quipu — Fase 6 · Entrega 7: generación y exportación por documento

## Punto de partida

Parche acumulativo sobre `quipu_fase6_entrega6_help.zip`; conserva DATA, Studio,
HELP, el logo PNG y los SVG locales. La carpeta `docs/` queda reservada para
GitHub Pages y no se modifica.

## Separación del flujo

- **Word:** DOCX y PDF. La interfaz usa **únicamente dxpdf** para la
  previsualización y exportación de PDF; no utiliza LibreOffice ni Microsoft
  Word como motor activo.
- **Certificate:** PNG, JPG y PDF con el diseño de certificado que esté cargado.
  Su PDF se compone directamente desde la imagen y **no necesita dxpdf**.
- El panel de exportación indica explícitamente el tipo de documento. No
  permite generar si la plantilla cargada corresponde a otro modo.
- Cambiar Word/Certificate renueva las opciones de formatos e invalida la
  descarga por lotes anterior; no se mezclan extensiones entre modos.
- La descarga de un documento individual usa el primer formato seleccionado
  del modo actual y la misma resolución para un certificado.

## Campo DPI

- Campo numérico editable **Resolution (DPI)**, solo en Certificate.
- Inicial **300**, enteros admitidos entre **72 y 1200**; se informa si un
  valor inválido impide generar.
- DPI controla los **píxeles reales** de PNG, JPG y el raster contenido en PDF;
  no solo cambia los metadatos. Quipu vuelve a componer texto, QR e imágenes
  directamente al tamaño de salida.
- Para poder relacionar la resolución con dimensiones físicas, se utiliza la
  caja de impresión **ISO A4** ya empleada por el exportador PDF previo. El
  fondo y los elementos conservan la relación de aspecto y se ajustan al área
  A4 sin deformaciones. Pueden quedar márgenes en PDF si la proporción del
  fondo no es A4. JPG aplana transparencia sobre blanco.
- El tamaño máximo de render es de 160 megapíxeles para protección de memoria.

## Motor PDF histórico

Se conservan las funciones R públicas (`docx_a_pdf`, detección de motores
legados) y el módulo de configuración heredado para compatibilidad con código
existente. Sus controles están ocultos y no intervienen en el flujo normal:
la interfaz establece `pdf_motor = "dxpdf"` incluso si una configuración local
anterior seleccionaba LibreOffice o Word. La eliminación técnica definitiva
podrá tratarse como una migración separada con cambio de API.

## Archivos principales

- `R/generacion_lotes.R`
- `R/certificados_render.R`
- `inst/app/ui.R`
- `inst/app/server.R`
- `inst/app/modulos/servidor/opciones_qr_word.R`
- `inst/app/modulos/servidor/configuracion_pdf.R`
- `inst/app/modulos/servidor/generacion_documentos.R`
- `inst/app/modulos/servidor/descargas_individuales.R`
- `inst/app/www/chasqui.css`
- `tests/testthat/test-fase6-entrega7.R`
- `tests/testthat/test-phase9-word-studio-ui.R` (una expectativa histórica)

## Validar en RStudio / Windows

```r
pkgload::load_all(".")
testthat::test_local(".")
quipu()
```

1. En **Word**, generar DOCX, PDF, ambos; comprobar que la vista previa
   utiliza dxpdf y que una ausencia de dxpdf se muestra como error explícito.
2. En **Certificate**, generar PNG, JPG, PDF por separado y combinados;
   verificar los archivos tanto individualmente como dentro de ZIP.
3. Probar DPI 150/300/600 con el mismo diseño y comparar dimensiones y
   nitidez; el texto y QR no deben desplazarse ni cambiar de proporción.
4. Cambiar de modo con una plantilla anterior cargada; Quipu debe impedir
   exportar el documento equivocado hasta seleccionar una plantilla válida.
5. Mantener una imagen de fondo distinta de A4 y comprobar que la imagen
   no se distorsiona y que los posibles márgenes del PDF son esperados.

**Limitación de verificación:** este entorno no contiene R/Rscript, por lo que
las pruebas con testthat y la generación real requieren ejecución en RStudio.
