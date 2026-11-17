# Quipu — publicación del sitio web personalizado

## Alcance de este parche

Este paquete actualiza **solo** archivos de la web, guías, metadatos y configuración. No modifica el motor de Word, Certificate, DXPDF ni la lógica de R/Shiny.

El sitio es HTML, CSS y JavaScript estáticos. No depende de Quarto, Bootstrap ni pkgdown, ni necesita un proceso de compilación. La web conserva las rutas de `docs/` y el logo actual de Quipu.

## GitHub Pages (una sola fuente de publicación)

1. Aplicar el parche en el proyecto Quipu existente, sobre la rama `quipu`.
2. Ejecutar `git status` y revisar los archivos afectados.
3. Confirmar los cambios en la rama `quipu` y subirla con `git push`.
4. **No** reemplazar `main` ni publicar directamente hasta revisar la integración.
5. Cuando el contenido de `main` se actualice mediante integración controlada, abrir **Settings → Pages → Build and deployment**.
6. Seleccionar **Deploy from a branch** con `main` y `/docs`.
7. Confirmar la URL publicada y comprobar todas las rutas: `/quipu/`, `/quipu/funciones.html`, `/quipu/guias.html`, `/quipu/apoyar.html`.

No activar simultáneamente un workflow de `pkgdown` que sobrescriba `docs/`. La carpeta `docs` debe estar versionada; el parche corrige `.gitignore`.

## Guías R y pkgdown

- `vignettes/` conserva los cinco artículos fuente del paquete R. Estas guías se actualizan al contenido vigente.
- `pkgdown/` conserva su configuración para documentación **técnica** del paquete, pero no debe sobrescribir la web personalizada.
- Si se decide generar una referencia técnica con `pkgdown`, hacerlo en otro directorio de salida o en otra rama, no en `docs/`.
- Los enlaces `vignettes/...` que aparecen en la documentación técnica son rutas al código fuente del proyecto, no enlaces de la web pública. En la web pública se utilizan `guias.html` y `funciones.html`.

## Archivos y privacidad

No subir al repositorio credenciales, `.Renviron`, secretos de Google, datos de usuarios ni material exportado. Este parche no agrega enlaces de cobro: la sección de donaciones informa que el medio oficial todavía no está configurado.

## Compatibilidad

La marca pública es Quipu. Algunos símbolos de compatibilidad heredados siguen presentes en el código R/NAMESPACE y en pruebas de migración; retirarlos sin pruebas rompería la API anterior. Este parche no los elimina intencionalmente.
