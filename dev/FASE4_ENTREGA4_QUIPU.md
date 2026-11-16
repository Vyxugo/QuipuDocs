# Quipu — Fase 4, entrega 4

## Base verificada

Se parte exactamente de `quipu_fase4_entrega3.zip`. En la computadora del
usuario esa entrega registró 1183 comprobaciones aprobadas, ninguna fallida,
ninguna advertencia y ninguna omisión. La aplicación Shiny también inició.

## Cambios realizados

Se han extraído cuatro responsabilidades desde `inst/app/server.R` a
`inst/app/modulos/servidor/`:

- `archivos_sesion.R`: caché de imágenes, registro y limpieza de temporales,
  conservación de la extensión de los archivos subidos.
- `mapeo_interfaz.R`: controles para asignar fuentes a campos DOCX y
  certificados. El auxiliar privado `mapping_ui` se llama `interfaz_mapeo`.
- `mapeo_valores.R`: actualización de las opciones de imagen y normalización
  reactiva de las asignaciones.
- `generacion_documentos.R`: invalidación de resultados, creación de lotes,
  mensajes y descarga ZIP. Se han renombrado únicamente dos variables locales:
  `dir` por `directorio_salida` y `res` por `resultado_lote`.

`server.R` pasó de 1455 a 1226 líneas. Los nuevos módulos se evalúan con
`sys.source(..., envir = parent.frame())`, preservando el entorno y el orden
de inicialización de la misma sesión Shiny.

## Sin modificaciones funcionales previstas

- No se han alterado `DESCRIPTION`, `NAMESPACE` ni las exportaciones R.
- La interfaz CSS, JavaScript y sus identificadores Shiny son idénticos.
- La autenticación Google y las partes sensibles del visor PDF y del lienzo
  del editor de certificados permanecen en el servidor original.
- No se han cambiado DXPDF, Microsoft Word ni LibreOffice.
- Sigue abriéndose el navegador predeterminado del usuario al invocar `chasqui()`.
- El nombre interno del paquete aún es `chasqui`, pendiente de la fase de
  identidad Quipu.

## Comprobaciones realizadas antes del empaquetado

- Comparación de todas las instrucciones trasladadas con el código original,
  revirtiendo únicamente los tres renombres de símbolos internos mencionados.
- Comprobación binaria de que los demás archivos anteriores se conservaron.
- Integridad del ZIP y preservación de la estructura del proyecto.
- Validación de los identificadores y contratos críticos mediante búsqueda estática.
- Prueba de sintaxis y funcionamiento JavaScript, si está disponible en el entorno.

Las pruebas R y Shiny deben ejecutarse en Windows, ya que no hay R instalado
en el entorno donde se preparó esta entrega. No se afirma una validación
funcional completa hasta superar las pruebas locales.

## Pasos para validar en RStudio

```r
pkgload::load_all(".")
testthat::test_local(".")
chasqui()
```

Comprobar específicamente:

1. Importación de datos y plantilla DOCX.
2. Asignación de campos y opciones de imagen.
3. Generación por lotes y descarga del ZIP.
4. Vista previa Word y edición de certificado.
5. Archivos temporales sin interferir con sesiones posteriores.

Si falla una prueba, conservar el resultado íntegro y usar el ZIP de la
Entrega 3 como versión de referencia.
