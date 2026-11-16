# Fase 6 — Entrega 1: identidad principal de Quipu

La intervención parte de `quipu_fase5_entrega2.zip`, aprobada en Windows por el usuario
con 1408 pruebas R y arranque correcto de `quipu()`.

## Cambios incluidos

- Marca principal QUIPU en la barra de navegación, título de pestaña y Quipu Studio.
- Icono original `quipu-marca.svg` de cuerdas y nudos. El anterior `chakana.svg` se conserva.
- Variables de los ocho colores acordados en `chasqui.css`, con ajustes de contraste.
- Tema Bootstrap actualizado para azul, oro, celeste, rojo, gris y texto oscuro.
- PDF de previsualización temporal identificado como `quipu_preview_pdf`.
- Mensajes visibles de diagnóstico y Google Sheets actualizados a Quipu.
- Enlaces al repositorio histórico conservados, con título aclaratorio. No se inventó repositorio nuevo.
- Pruebas de identidad visual añadidas sin editar los tests anteriores.

## Contratos que no cambian

Se conservaron `R/`, `DESCRIPTION`, `NAMESPACE`, los datos de muestra,
la lógica DOCX, los motores PDF, los identificadores de controles Shiny,
los canales de mensajería JavaScript, las rutas locales de credenciales,
las plantillas Word y el diseño de certificados.

En esta entrega **no** se cambia el nombre de los recursos `chasqui.css` o
`chasqui.js`, ni se modifica `deploy/` (versión histórica). Su cambio coordinado,
si se decide, requiere pruebas adicionales.

## Pruebas pendientes en Windows

Ejecutar `pkgload::load_all(".")`, `testthat::test_local(".")` y `quipu()`.
Comprobar las tres áreas: Data, Word PDF y Certificate Studio. El visor nativo
puede mostrar `quipu_preview_pdf` como nombre del documento.

La paleta afecta **solo a la interfaz**: no modifica el color de los objetos
de certificados, el PDF, el DOCX ni sus imágenes integradas.
