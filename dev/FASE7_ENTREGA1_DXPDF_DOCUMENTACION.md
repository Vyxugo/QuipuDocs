# Quipu — Fase 7 / Entrega 1 — eliminación de motores heredados

Base: Fase 6 / Entrega 9.

## Implementado
- Núcleo DOCX a PDF exclusivo de dxpdf; no se ejecuta Word COM ni LibreOffice.
- Funciones públicas con argumentos heredados conservados durante la migración.
- `detectar_motor_pdf('word')` y `detectar_motor_pdf('libreoffice')` devuelven cadena vacía.
- `docx_a_png` utiliza dxpdf + `pdftoppm`, o magick si puede leer PDF.
- Word Settings: solo diagnóstico y prueba de dxpdf. Se eliminan instaladores WinGet,
  preferencias y controles ocultos del conversor anterior.
- README, NEWS, manuales y pruebas actualizadas.

## Pendiente de validación, NO dar por finalizado
1. En Windows, ejecutar `pkgload::load_all('.')` y `testthat::test_local('.')`.
2. Comprobar `quipu()` y cambios de modo Word/Certificate con datos.
3. Probar DOCX, PDF, PNG, JPG y ZIP de 1 y varias filas.
4. Probar imágenes Drive públicas (incluida una con error y otra válida), QR,
   Word shapes Fit/Fill y la conservación del formato de las plantillas.
5. Confirmar PDF.js local/offline, actualización sin salto de página y navegador Original.
6. Ejecutar `devtools::document()` y `devtools::check()` con R instalado.

## Compatibilidad
- `chasqui()` permanece como alias. Los nombres antiguos de recursos
  JS/CSS y tokens OAuth se mantienen deliberadamente.
- En Entrega 1, `docs/` estaba reservado; la Entrega 2 agrega el sitio estático sin publicarlo.
- Se requiere `dxpdf` en el Python elegido por el sistema para exportar Word a PDF;
  no se instala automáticamente ni se recurre a otro conversor silenciosamente.
