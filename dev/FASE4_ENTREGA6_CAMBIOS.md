# Fase 4 — Entrega 6

## Alcance

Se reorganizó el servidor Shiny trasladando a archivos independientes las
responsabilidades de autenticación de Google, importación de datos,
configuración del motor PDF, previsualización DOCX/PDF y presentación de
certificados. Cada módulo se ejecuta en el mismo entorno reactivo y en el
mismo orden que el código original.

No se alteraron las funciones públicas del paquete, `DESCRIPTION`,
`NAMESPACE`, los estilos, JavaScript ni los motores de conversión PDF. El
identificador interno continúa siendo `chasqui` hasta la fase de migración.

Las pruebas históricas que buscaban el código completo en `server.R` ahora
utilizan un auxiliar de lectura para revisar también los bloques extraídos,
sin renunciar a sus comprobaciones. El auxiliar solo se carga en `testthat`.

## Validación requerida en Windows

1. `pkgload::load_all(".")`
2. `testthat::test_local(".")`
3. `chasqui()`
4. Revisar Google Sheets pública/privada (si es posible), Excel y CSV,
   previsualización Word/PDF, editor de certificados, QR, exportación y lotes.

La ejecución de R y la conversión DXPDF real no se han realizado en este
entorno. El código previo para Word/LibreOffice sigue disponible.
