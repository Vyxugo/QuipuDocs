# Quipu — Fase 7 / Entrega 2: sitio de documentación para GitHub Pages

Esta entrega usa `docs/` **exclusivamente** para el sitio estático de Quipu.
No coloca código R, archivos personales, certificados ni datos de usuarios allí.

## Archivos

- `docs/index.html`: página de inicio, flujo, DATA, Word, Certificate, instalación y ayuda.
- `docs/assets/site.css`: diseño adaptable y sin CDNs externos.
- `docs/assets/quipu-logo.png`: copia del logotipo PNG de la aplicación.
- `docs/.nojekyll`: evita que Jekyll modifique estos archivos estáticos.

El antiguo workflow `.github/workflows/pkgdown.yaml` se retira porque generaba
y desplegaba un sitio distinto en la rama `gh-pages` y podía sobrescribir
`docs/`. La configuración de Pages queda bajo control explícito del repositorio.

## Publicación (acción del propietario del repositorio)

1. Subir esta versión a la rama `main` del repositorio `Vyxugo/quipu`.
2. Abrir **Settings → Pages**.
3. En **Build and deployment** elegir **Deploy from a branch**.
4. Seleccionar rama **main**, carpeta **/docs** y guardar.
5. Comprobar el enlace de Pages anunciado por GitHub, imágenes y navegación.

Esta preparación de archivos **no publica nada** ni confirma el estado del repositorio remoto.

## QA pendiente

- Verificar la web en navegadores móviles reales, enlaces GitHub y teclado.
- Revisar textos finales antes de publicación pública.
- Mantener un único mecanismo de Pages (main/docs, o GitHub Actions, no ambos).
