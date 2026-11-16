# Quipu: Fase 6, entrega 2

## Alcance

Segunda pasada visual sobre la interfaz Shiny existente. Se mantiene el nombre
`quipu` y la paleta de ocho colores oficial. El ajuste se concentra en
`inst/app/www/chasqui.css`: no cambia `ui.R`, `server.R`, los canales de
JavaScript, los motores PDF, las plantillas ni las exportaciones.

## Intervenciones

- Estados visibles de foco, selección, hover y deshabilitado en botones,
  pestañas y controles de formulario.
- Alertas y notificaciones coherentes con el azul, oro y rojo institucional.
- Paginación y desplazamiento horizontal de tablas sin truncar su contenido.
- Controles de Word y certificados que se adaptan a ventanas más estrechas.
- Reglas responsivas a 1100, 900, 700 y 480 px. La vista previa conserva su
  contenedor de documento y el panel de exportación limita su ancho a la ventana.
- Respeto de la preferencia del sistema para reducir animaciones.

## Compatibilidad protegida

Se conservan `chasqui.css`, `chasqui.js`, `chasqui-studio.js`, los IDs de Shiny y
la nomenclatura interna que mantiene la comunicación del frontend. Los colores
de las plantillas Word y de los certificados no se modifican.

## Validación

- Integridad del ZIP: comprobada antes de entregar.
- Análisis sintáctico de la hoja de estilos: ejecutado antes de entregar.
- Pruebas estructurales nuevas: `tests/testthat/test-fase6-entrega2.R`.
- La batería completa de R requiere ejecución en Windows/RStudio.
- El aspecto final de la interfaz Shiny debe comprobarse en el navegador real.

## Pruebas manuales recomendadas

1. Abrir `quipu()` y probar la página Data con un Excel; comprobar tabla y paginación.
2. Abrir Google Sheets y comprobar que el panel de autorización siga visible.
3. Abrir una plantilla Word, cambiar entre Template/Fields/Settings y recorrer
   las dos páginas del PDF.
4. Abrir un certificado, seleccionar un objeto, ajustar su formato y exportar.
5. Reducir el navegador a aproximadamente 1024, 768 y 390 px de ancho. Comprobar
   navegación, acceso a controles, panel de propiedades y visor.
6. Abrir el panel de exportación y verificar que se pueda cerrar y desplazarse.

Los PDF y el mecanismo DXPDF no se alteran en esta entrega.
