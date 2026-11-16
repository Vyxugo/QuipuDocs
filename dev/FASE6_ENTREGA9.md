# Quipu — Fase 6 / Entrega 9 — cierre visual técnico

Base: parche previo a Entrega 9 del visor PDF persistente.

- Estados de foco por teclado claramente visibles en los controles principales.
- Barra del visor PDF adaptada a pantallas estrechas sin bloquear navegación.
- Respeta `prefers-reduced-motion`; no altera el lienzo de certificados ni la presentación PDF.
- Se preservan la carpeta `docs/`, los SVG locales y el logotipo original.

**Límite:** la QA de navegador con datos simulados no sustituye pruebas
reales del servidor R/Shiny. Probar DATA, Word, Certificate, Export y Help
en Windows y varios anchos de ventana antes de declarar Fase 6 cerrada.
