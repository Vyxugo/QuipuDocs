# Fase 5 — Entrega 1: nombre técnico del paquete

Base: `quipu_fase4_figuras_pdf_corregidas.zip` (1 359 pruebas aprobadas por el usuario).

## Aplicado

- `DESCRIPTION`: `Package: quipu` y versión de desarrollo `0.3.0.9004`.
- `R/entrada_aplicacion.R`: nuevo punto de entrada `quipu()`; `chasqui()` delega y conserva la firma.
- `NAMESPACE`, manuales y tests: exportaciones y búsquedas de recursos adaptadas.
- `inst/app/`: referencias al namespace `quipu::` / `quipu:::` y recursos del paquete.
- Documentación técnica mínima y ejemplos `library(quipu)`.
- Pruebas de compatibilidad y continuidad de identificadores añadidas.

## Conservado intencionalmente

- Presentación visual CHASQUI, archivos CSS/JS y canales de mensajes Shiny.
- `R_user_dir("chasqui", ...)`: ajustes PDF, sesiones y credenciales locales existentes.
- Atributos `chasqui_*` del modelo de datos, formatos OOXML y archivos temporales.
- Motor PDF, DXPDF, configuración LibreOffice y COM existentes (sin cambios).
- Proyecto RStudio `quipu.Rproj`.
- `deploy/` es histórico e independiente; no constituye una versión desplegable de Quipu.
- URLs de GitHub y documentación publicada: siguen enlazando al repositorio antiguo hasta que se cree otro.

## Verificaciones necesarias en Windows

```r
pkgload::load_all(".")       # Debe mostrar Loading quipu
testthat::test_local(".")    # Objetivo: FAIL 0, WARN 0, SKIP 0
quipu()                       # Abre el navegador predeterminado
chasqui(ejecutar = FALSE)    # Compatibilidad con scripts previos
```

Además, probar plantillas Word con QR y figuras, generación por lotes y editor de certificados.
No desinstalar automáticamente el paquete anterior de R: renombrar un paquete cambia su namespace.
