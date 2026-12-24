const STRINGS = {"es":{"hero.pill":"Quipu · R + Shiny · Código abierto","hero.title1":"Cada dato","hero.title2":"tiene una historia.","hero.title3":"Dale forma.","hero.desc":"Convierte tablas en documentos, certificados e imágenes personalizadas. Diseña una vez, conecta los campos y genera sin repetir el trabajo.","hero.cta":"Comenzar con Quipu","hero.more":"Descubre cómo funciona","hero.certs":"Certificados","story.image":"Ilustración conceptual inspirada en los quipus andinos","story.heading":"¿Por qué se llama Quipu?","story.para1":"Los quipus —también llamados khipus— fueron sistemas andinos de registro construidos con cordones y nudos. En el mundo inca, el color, la posición y los nudos ayudaban a organizar y registrar información.","story.para2":"Nuestro software toma ese nombre como inspiración: vincular datos, darles estructura y transformarlos en documentos útiles. Es un homenaje a una forma andina de pensar la información, no una reproducción del sistema histórico.","story.source":"Conoce el quipu histórico en Smithsonian","value.title":"Tres ideas. Un mismo flujo.","value.sub":"Los datos, el diseño y el resultado permanecen conectados.","value.a":"Conecta tus datos","value.a.desc":"Trabaja con hojas de cálculo, tablas pegadas o registros manuales.","value.b":"Diseña a tu manera","value.b.desc":"Utiliza plantillas de Word o un lienzo para certificados con texto, imágenes y QR.","value.c":"Genera y comparte","value.c.desc":"Produce un documento o un lote, revisa el resultado y exporta los archivos.","gallery.title":"Imagina lo que puedes crear.","gallery.lead":"Un recorrido visual por las posibilidades de Quipu. Las imágenes son ilustrativas.","a11y.previous":"Imagen anterior","a11y.next":"Imagen siguiente","a11y.carousel":"Galería de Quipu","slide.a":"Información ordenada","slide.a.desc":"Importa registros y define los campos que usarás.","slide.link":"Explorar funciones","slide.b":"Documentos que se personalizan","slide.b.desc":"Combina campos, valores y códigos QR en plantillas Word.","slide.c":"Tu certificado, tu composición","slide.c.desc":"Coloca textos e imágenes sobre un fondo y controla su disposición.","slide.d":"Un ejemplo listo para adaptar","slide.d.desc":"Empieza con los recursos de muestra y reemplaza sus campos.","slide.learn":"Ver ejemplos","a11y.slides":"Seleccionar imagen","banner.title":"Empieza con tus propios datos.","banner.desc":"Quipu es software en desarrollo. Puedes explorar el código, probar sus funciones y ayudar a mejorarlas.","banner.cta":"Ver cómo instalar","nav.home":"Inicio","nav.functions":"Funciones","nav.guides":"Guías","nav.support":"Apoyar","a11y.skip":"Saltar al contenido","a11y.language":"Seleccionar idioma","a11y.menu":"Abrir menú","footer.desc":"Del dato al documento, con una identidad inspirada en los Andes.","footer.status":"Proyecto de código abierto en desarrollo","footer.note":"Sitio informativo · Las funciones pueden cambiar","feat.title":"Herramientas para transformar datos en documentos.","feat.lead":"Desde la fuente de información hasta la exportación: conoce las posibilidades actuales y sus requisitos.","feat.data":"Datos","feat.cert":"Certificados","feat.qr":"Imágenes y QR","feat.roadmap":"En desarrollo","feat.data.title":"Tus registros son el punto de partida.","feat.data.desc":"Importa Excel o CSV, conecta una hoja de Google autorizada, pega tablas o crea registros manualmente. Después revisa columnas y filas antes de generar archivos.","feat.data.1":"Nombres de campos normalizados","feat.data.2":"Selección de hojas y vista de datos","feat.data.3":"Manejo de imágenes en celdas compatibles","feat.how":"Aprende a usarlo","feat.word.title":"Plantillas Word que cambian con cada fila.","feat.word.desc":"Escribe campos como {{nombre}} y {{fecha}} en un DOCX, vincúlalos a los datos y prepara una salida individual o en lote. La conversión de DOCX a PDF requiere dxpdf.","feat.word.1":"Sustitución de campos","feat.word.2":"Texto, imágenes y códigos QR compatibles","feat.word.3":"Vista previa y exportación","feat.cert.title":"Un lienzo para diseñar certificados.","feat.cert.desc":"Combina un fondo con objetos de texto, imagen y QR. Configura tamaño, posición, estilo y alineación antes de crear PNG, JPG o PDF.","feat.cert.1":"Edición visual de objetos","feat.cert.2":"Posiciones y dimensiones configurables","feat.cert.3":"Diseños reutilizables en JSON","feat.cert.note":"La sincronización del editor aún requiere pruebas de integración en RStudio.","feat.images.title":"Imágenes y QR integrados en tu flujo.","feat.images.desc":"Trabaja con imágenes locales o recursos HTTPS públicos compatibles. Los códigos QR pueden formar parte de documentos Word o certificados.","feat.images.1":"Validación de formato y tamaño","feat.images.2":"Caché privada para imágenes remotas","feat.images.3":"Restricciones para direcciones no públicas","feat.road.title":"Todavía estamos construyendo.","feat.road.desc":"Quipu está en desarrollo. La internacionalización, la coherencia de las pruebas y algunos detalles del editor se están validando. Esta web describe funcionalidades y objetivos, no una garantía de estabilidad.","feat.road.cta":"Reportar un problema","guides.title":"Tu primera creación con Quipu.","guides.desc":"Una guía práctica para instalar, preparar datos y generar documentos sin perderte en la configuración.","guides.toc":"En esta guía","guides.install":"Instalación","guides.examples":"Ejemplos","guides.data":"Datos","guides.cert":"Certificados","guides.images":"Imágenes y Google","guide.install.title":"Instala y abre la aplicación.","guide.install.desc":"Abre quipu.Rproj en RStudio desde la carpeta del proyecto. Carga el paquete en desarrollo y ejecuta la aplicación local.","guide.install.note":"Cuando las dependencias estén instaladas y el paquete integrado, también podrás usar library(QuipuDocs). Las pruebas de la reconstrucción siguen pendientes.","guide.examples.title":"Empieza con archivos de ejemplo.","guide.examples.desc":"Los ejemplos están en inst/templates/. Incluyen datos de Excel, una plantilla Word, un fondo y un diseño de certificado.","guide.data.title":"Carga los datos que necesitas.","guide.data.desc":"Selecciona un Excel o CSV, pega una tabla o elige Google Sheets si tienes autorización. Comprueba encabezados, valores y filas antes de crear el lote.","guide.word.title":"Conecta los campos en Word.","guide.word.desc":"Inserta marcadores entre llaves dobles en el DOCX y asígnales columnas o valores manuales. Revisa la vista previa y elige el formato de exportación.","guide.word.note":"La conversión a PDF desde Word utiliza dxpdf, que debe estar disponible en el entorno Python configurado.","guide.cert.title":"Diseña tu certificado.","guide.cert.desc":"Elige un fondo, añade objetos, vincula campos y organiza las posiciones del lienzo. Antes de generar documentos reales, comprueba el resultado visual con tus datos.","guide.images.title":"Comprueba permisos y recursos externos.","guide.images.desc":"Las imágenes web deben ser accesibles mediante HTTPS público compatible. Google Sheets necesita credenciales OAuth y, para imágenes nativas, el despliegue correcto del puente de Apps Script.","guide.images.note":"No compartas tokens OAuth ni enlaces privados de contenido en reportes de errores.","support.title":"Quipu crece cuando compartimos conocimiento.","support.lead":"Si te resulta útil, puedes contribuir con ideas, pruebas, documentación o reportes de errores.","support.bugs":"Reporta errores","support.bugs.desc":"Describe qué intentaste hacer, qué esperabas y qué ocurrió. Si puedes, incluye pasos para reproducir el problema sin compartir datos privados.","support.code":"Revisa el código","support.code.desc":"Consulta la arquitectura, las pruebas y los cambios de la versión de desarrollo. Puedes proponer mejoras mediante contribuciones al repositorio.","support.repo":"Ver repositorio","support.docs":"Mejora las guías","support.docs.desc":"Ayuda a identificar pasos confusos, ejemplos incompletos y textos que necesiten una explicación más clara en español o inglés.","support.guides":"Abrir guías","support.last":"Un proyecto abierto, construido con cuidado.","support.last.desc":"Quipu continúa en desarrollo. Tu retroalimentación ayuda a priorizar mejoras reales para quienes trabajan con datos y documentos.","alt.editor":"Ejemplo ilustrativo del editor de certificados","alt.data2":"Tabla de datos ilustrativa","alt.word2":"Documento con marcadores variables","alt.canvas":"Lienzo de certificados ilustrativo","alt.threads":"Ilustración contemporánea de cuerdas anudadas multicolores","alt.data":"Vista ilustrativa de una tabla de datos organizada","alt.word":"Ilustración de un documento Word con campos variables y QR","alt.studio":"Ilustración del editor visual de certificados con un texto seleccionado","alt.background":"Fondo de certificado de ejemplo incluido en Quipu"},"en":{"hero.pill":"Quipu · R + Shiny · Open source","hero.title1":"Every piece of data","hero.title2":"has a story.","hero.title3":"Give it shape.","hero.desc":"Turn tables into documents, certificates and personalized images. Design once, connect your fields and generate without repeating the work.","hero.cta":"Get started with Quipu","hero.more":"See how it works","hero.certs":"Certificates","story.image":"Conceptual illustration inspired by Andean quipus","story.heading":"Why the name Quipu?","story.para1":"Quipus, also spelled khipus, were Andean recording systems made of cords and knots. In the Inca world, color, position and knots helped organize and record information.","story.para2":"Our software takes its name as inspiration: linking data, structuring it and turning it into useful documents. It pays tribute to an Andean way of organizing information, rather than recreating the historical system.","story.source":"Explore historical quipus at the Smithsonian","value.title":"Three ideas. One workflow.","value.sub":"Data, design and output stay connected.","value.a":"Connect your data","value.a.desc":"Work with spreadsheets, pasted tables or manual records.","value.b":"Design your way","value.b.desc":"Use Word templates or a certificate canvas with text, images and QR codes.","value.c":"Generate and share","value.c.desc":"Produce one document or a batch, preview the result and export your files.","gallery.title":"Imagine what you can create.","gallery.lead":"A visual tour of Quipu’s possibilities. Images are illustrative.","a11y.previous":"Previous image","a11y.next":"Next image","a11y.carousel":"Quipu gallery","slide.a":"Organized information","slide.a.desc":"Import records and define the fields you need.","slide.link":"Explore features","slide.b":"Documents that personalize themselves","slide.b.desc":"Combine fields, values and QR codes in Word templates.","slide.c":"Your certificate, your composition","slide.c.desc":"Place text and images over a background and control their layout.","slide.d":"An example ready to customize","slide.d.desc":"Start with sample resources and replace their fields.","slide.learn":"See examples","a11y.slides":"Select image","banner.title":"Start with your own data.","banner.desc":"Quipu is software in development. Explore the code, try the features and help improve them.","banner.cta":"How to install","nav.home":"Home","nav.functions":"Features","nav.guides":"Guides","nav.support":"Support","a11y.skip":"Skip to content","a11y.language":"Select language","a11y.menu":"Open menu","footer.desc":"From data to documents, with an identity inspired by the Andes.","footer.status":"Open-source project in development","footer.note":"Informational site · Features may change","feat.title":"Tools for turning data into documents.","feat.lead":"From your data source to export: explore current capabilities and their requirements.","feat.data":"Data","feat.cert":"Certificates","feat.qr":"Images and QR","feat.roadmap":"In development","feat.data.title":"Your records are the starting point.","feat.data.desc":"Import Excel or CSV, connect an authorized Google Sheet, paste tables or create manual records. Review rows and columns before generating files.","feat.data.1":"Normalized field names","feat.data.2":"Sheet selection and data preview","feat.data.3":"Support for compatible in-cell images","feat.how":"Learn how to use it","feat.word.title":"Word templates that change with each row.","feat.word.desc":"Write fields such as {{name}} and {{date}} in a DOCX, map them to your data and prepare a single file or a batch. DOCX-to-PDF conversion requires dxpdf.","feat.word.1":"Field replacement","feat.word.2":"Compatible text, images and QR codes","feat.word.3":"Preview and export","feat.cert.title":"A canvas for designing certificates.","feat.cert.desc":"Combine a background with text, image and QR objects. Adjust size, position, style and alignment before creating PNG, JPG or PDF outputs.","feat.cert.1":"Visual object editing","feat.cert.2":"Configurable positions and dimensions","feat.cert.3":"Reusable JSON designs","feat.cert.note":"Editor synchronization still requires integration testing in RStudio.","feat.images.title":"Images and QR built into your workflow.","feat.images.desc":"Work with local images or compatible public HTTPS resources. QR codes can be part of Word documents or certificates.","feat.images.1":"Format and size validation","feat.images.2":"Private cache for remote images","feat.images.3":"Restrictions for non-public URLs","feat.road.title":"Still a work in progress.","feat.road.desc":"Quipu is in development. Internationalization, test coverage and aspects of the editor are still being validated. This website describes features and goals, not a stability guarantee.","feat.road.cta":"Report an issue","guides.title":"Your first creation with Quipu.","guides.desc":"A practical guide to installing Quipu, preparing data and generating documents without getting lost in setup.","guides.toc":"On this page","guides.install":"Installation","guides.examples":"Examples","guides.data":"Data","guides.cert":"Certificates","guides.images":"Images and Google","guide.install.title":"Install and open the app.","guide.install.desc":"Open quipu.Rproj in RStudio from the project folder. Load the development package and launch the local app.","guide.install.note":"Once dependencies are installed and the package is fully integrated, you can also use library(QuipuDocs). Reconstruction testing is still pending.","guide.examples.title":"Start with sample files.","guide.examples.desc":"Examples live in inst/templates/. They include Excel data, a Word template, a background and a certificate design.","guide.data.title":"Load the data you need.","guide.data.desc":"Select Excel or CSV, paste a table or choose Google Sheets if you have authorization. Check headers, values and rows before creating a batch.","guide.word.title":"Map fields in Word.","guide.word.desc":"Insert double-brace placeholders in your DOCX and map them to columns or manual values. Review the preview and choose an export format.","guide.word.note":"Converting Word to PDF uses dxpdf, which must be available in the configured Python environment.","guide.cert.title":"Design your certificate.","guide.cert.desc":"Choose a background, add objects, bind fields and arrange positions on the canvas. Before generating real documents, inspect the visual output with your data.","guide.images.title":"Check permissions and external resources.","guide.images.desc":"Web images must be reachable through compatible public HTTPS URLs. Google Sheets requires OAuth credentials and, for native images, a properly deployed Apps Script bridge.","guide.images.note":"Do not share OAuth tokens or private content URLs in bug reports.","support.title":"Quipu grows when we share knowledge.","support.lead":"If you find it useful, contribute ideas, testing, documentation or bug reports.","support.bugs":"Report issues","support.bugs.desc":"Describe what you tried, what you expected and what happened. Include reproducible steps without sharing private data.","support.code":"Explore the code","support.code.desc":"Explore the architecture, tests and development changes. Suggest improvements through repository contributions.","support.repo":"View repository","support.docs":"Improve the guides","support.docs.desc":"Help identify unclear steps, missing examples and text that needs a clearer explanation in Spanish or English.","support.guides":"Open guides","support.last":"An open project, built with care.","support.last.desc":"Quipu remains in development. Your feedback helps prioritize real improvements for people working with data and documents.","alt.editor":"Illustrative example of the certificate editor","alt.data2":"Illustrative data table","alt.word2":"Document with variable placeholders","alt.canvas":"Illustrative certificate canvas","alt.threads":"Contemporary illustration of colorful knotted cords","alt.data":"Illustrative view of an organized data table","alt.word":"Illustration of a Word document with variable fields and QR code","alt.studio":"Illustration of the certificate editor with a selected text object","alt.background":"Example certificate background included with Quipu"}};
// Additional homepage labels. Keep the original bilingual catalog intact.
Object.assign(STRINGS.es, {
  "preview.aria":"Vista ilustrativa del flujo de Quipu",
  "preview.alt":"Ilustración de Quipu Studio con un certificado en edición",
  "preview.status":"Diseña una vez",
  "preview.output":"DOCX · PDF · PNG",
  "preview.data":"Datos conectados",
  "preview.caption":"Vista ilustrativa, no una captura de la aplicación",
  "value.kicker":"CÓMO FUNCIONA",
  "story.kicker":"NUESTRO NOMBRE",
  "gallery.kicker":"POSIBILIDADES"
});
Object.assign(STRINGS.en, {
  "preview.aria":"Illustration of the Quipu workflow",
  "preview.alt":"Illustration of Quipu Studio with a certificate being edited",
  "preview.status":"Design once",
  "preview.output":"DOCX · PDF · PNG",
  "preview.data":"Connected data",
  "preview.caption":"Illustrative view, not an app screenshot",
  "value.kicker":"HOW IT WORKS",
  "story.kicker":"OUR NAME",
  "gallery.kicker":"POSSIBILITIES"
});
// Home page copy; other pages continue using the existing dictionary.
Object.assign(STRINGS.es, {
  "home.hero.title":"Genera documentos personalizados a partir de tus datos.",
  "home.hero.lead":"De Excel, CSV o Google Sheets a documentos Word, certificados y exportaciones PDF: todo desde una aplicación Shiny local.",
  "home.hero.start":"Comenzar con Quipu",
  "home.hero.steps":"Ver cómo funciona",
  "home.hero.signals.label":"Características principales",
  "home.hero.signal1":"Plantillas reutilizables",
  "home.hero.signal2":"Campos vinculados",
  "home.hero.signal3":"Exportación por lotes",
  "home.cap.kicker":"EN UNA SOLA APLICACIÓN",
  "home.cap.title":"De los datos al documento final.",
  "home.cap.lead":"Cuatro funciones conectadas, sin repetir las mismas tareas.",
  "home.cap.data":"Importa datos",
  "home.cap.data.desc":"Excel, CSV y Google Sheets con autorización.",
  "home.cap.word":"Plantillas Word",
  "home.cap.word.desc":"Conecta marcadores del DOCX con columnas de datos.",
  "home.cap.cert":"Diseña certificados",
  "home.cap.cert.desc":"Organiza textos, imágenes y QR en un lienzo visual.",
  "home.cap.export":"Genera archivos",
  "home.cap.export.desc":"Previsualiza registros y exporta documentos o lotes.",
  "home.why.kicker":"POR QUÉ QUIPU",
  "home.why.title":"Menos trabajo repetitivo. Más control.",
  "home.why.lead":"Mantén tus plantillas y datos conectados mientras preparas cada documento.",
  "home.why.one":"Una plantilla, múltiples registros",
  "home.why.one.desc":"Evita editar cada documento manualmente.",
  "home.why.two":"Texto, imágenes y códigos QR",
  "home.why.two.desc":"Vincula distintos tipos de contenido a tus datos.",
  "home.why.three":"Flujo local y abierto",
  "home.why.three.desc":"Trabaja en tu entorno R y Shiny con un proyecto de código abierto.",
  "value.title":"Tres pasos para empezar.",
  "value.sub":"Carga tus datos, personaliza el diseño y genera los archivos.",
  "gallery.kicker":"DENTRO DE QUIPU",
  "gallery.title":"Explora el flujo de trabajo.",
  "gallery.lead":"Un recorrido visual por datos, Word y certificados. Por ahora usamos ilustraciones; las capturas reales llegarán después.",
  "banner.title":"Empieza con tus propios datos.",
  "banner.desc":"Prueba Quipu localmente, consulta los ejemplos y explora el código fuente.",
  "banner.cta":"Ver cómo instalar"
});
Object.assign(STRINGS.en, {
  "home.hero.title":"Generate personalized documents from your data.",
  "home.hero.lead":"From Excel, CSV or Google Sheets to Word documents, certificates and PDF exports — all from one local Shiny app.",
  "home.hero.start":"Get started",
  "home.hero.steps":"See how it works",
  "home.hero.signals.label":"Key capabilities",
  "home.hero.signal1":"Reusable templates",
  "home.hero.signal2":"Connected fields",
  "home.hero.signal3":"Batch exports",
  "home.cap.kicker":"ONE CONNECTED WORKSPACE",
  "home.cap.title":"From data to finished documents.",
  "home.cap.lead":"Four connected capabilities, without repeating the same work.",
  "home.cap.data":"Import data",
  "home.cap.data.desc":"Excel, CSV and authorized Google Sheets.",
  "home.cap.word":"Word templates",
  "home.cap.word.desc":"Connect DOCX placeholders to data columns.",
  "home.cap.cert":"Design certificates",
  "home.cap.cert.desc":"Arrange text, images and QR codes on a visual canvas.",
  "home.cap.export":"Generate files",
  "home.cap.export.desc":"Preview records and export documents or batches.",
  "home.why.kicker":"WHY QUIPU",
  "home.why.title":"Less repetitive editing. More control.",
  "home.why.lead":"Keep your templates and data connected as you prepare each document.",
  "home.why.one":"One template, many records",
  "home.why.one.desc":"Avoid editing every document by hand.",
  "home.why.two":"Text, images and QR codes",
  "home.why.two.desc":"Bind different types of content to your data.",
  "home.why.three":"Local and open workflow",
  "home.why.three.desc":"Work in your R and Shiny environment with an open-source project.",
  "value.title":"Three steps to get started.",
  "value.sub":"Load your data, customize a template and generate files.",
  "gallery.kicker":"INSIDE QUIPU",
  "gallery.title":"Explore the workflow.",
  "gallery.lead":"A visual tour of data, Word and certificates. Illustrations are temporary; actual screenshots can be added later.",
  "banner.title":"Start with your own data.",
  "banner.desc":"Try Quipu locally, browse the examples and explore the source code.",
  "banner.cta":"Installation guide"
});

Object.assign(STRINGS.es, {"home.hero.app":"Abrir la app en línea"});
Object.assign(STRINGS.en, {"home.hero.app":"Open the online app"});
Object.assign(STRINGS.es, {"news.v031.title":"QuipuDocs 0.3.1","news.v031.status":"Disponible en GitHub y en la app en línea · Próximo envío a CRAN","news.v031.item1":"Nueva pestaña Manuscrito: aplica la plantilla Word de una revista a tu artículo sin cambiar el texto. Incluye tres plantillas generales y un manuscrito de ejemplo.","news.v031.item2":"En los manuscritos, los títulos, figuras y tablas se mantienen juntos con su texto, y las tablas largas repiten el encabezado en cada página.","news.v031.item3":"Vista previa por páginas de cartas y manuscritos, con encabezados y logos, sin necesidad de un conversor de PDF.","news.v031.item4":"Elige el nombre y la carpeta de los archivos al exportar por lotes.","news.v031.item5":"Los certificados se revisan y exportan más rápido, y los textos grandes ya no se dividen en dos líneas si caben en una.","news.v031.item6":"Corregido: un código QR u otro objeto movido varias veces ya no vuelve a su posición anterior.","news.v031.item7":"Las descargas funcionan en la app en línea, y el menú y los botones siguen el idioma elegido.","nav.news":"Novedades","news.title":"Novedades","news.lead":"Historial de versiones de Quipu.","news.version":"QuipuDocs 0.3.0","news.status":"Publicada en CRAN el 23 de diciembre de 2026","news.item1":"Aplicación local en R y Shiny para generar documentos y certificados personalizados.","news.item2":"Flujos para importar datos, vincular campos y generar archivos individuales o por lotes.","news.item3":"Interfaz y guías disponibles en español e inglés.","news.note":"Primera versión de QuipuDocs publicada en CRAN."});
Object.assign(STRINGS.en, {"news.v031.title":"QuipuDocs 0.3.1","news.v031.status":"Available on GitHub and in the online app · Next CRAN submission","news.v031.item1":"New Manuscript tab: apply a journal's Word template to your article without changing its text. Three general templates and an example manuscript are included.","news.v031.item2":"In manuscripts, headings, figures and tables stay with their text, and long tables repeat the header row on each page.","news.v031.item3":"Page-by-page preview of letters and manuscripts, with headers and logos, without a PDF converter.","news.v031.item4":"Choose the name and folder of the files in batch exports.","news.v031.item5":"Certificates are checked and exported faster, and large texts no longer break into two lines when they fit in one.","news.v031.item6":"Fixed: a QR code or other object moved several times no longer returns to its earlier position.","news.v031.item7":"Downloads work in the online app, and the menu and buttons follow the chosen language.","nav.news":"News","news.title":"News","news.lead":"Quipu version history.","news.version":"QuipuDocs 0.3.0","news.status":"Published on CRAN on December 23, 2026","news.item1":"A local R and Shiny app for generating personalized documents and certificates.","news.item2":"Workflows to import data, map fields and generate individual files or batches.","news.item3":"Interface and guides available in English and Spanish.","news.note":"First QuipuDocs release published on CRAN."});

Object.assign(STRINGS.es, {"nav.package":"Paquete","package.title":"QuipuDocs","package.lead":"Paquete de R para convertir filas de datos en documentos y certificados personalizados.","package.version":"Versión 0.3.0","package.status":"Publicada en CRAN · La versión 0.3.1 está en GitHub","package.install.title":"Instalación","package.install.desc":"Instala la versión de CRAN y carga QuipuDocs desde R:","package.links.title":"Enlaces","package.cran.title":"Ver en CRAN","package.cran.desc":"Consulta la ficha oficial, el manual y los resultados de las pruebas.","package.source.title":"Explorar el código fuente","package.source.desc":"Consulta los archivos y el desarrollo del paquete.","package.issues.title":"Informar de un error","package.issues.desc":"Reporta problemas o comparte sugerencias para mejorar QuipuDocs.","package.support.title":"Apoya el proyecto","package.support.desc":"Contribuye con ideas, documentación y comentarios.","package.apps.title":"Más aplicaciones","package.apps.desc":"Huito es otro paquete de R de Flavio Lozano-Isla y Victor-Hugo Baldera-Chapoñan, orientado al diseño de etiquetas.","package.license.title":"Licencia","package.license.desc":"QuipuDocs se distribuye bajo la licencia GNU GPL versión 3.","package.license.link":"Leer la licencia GPL-3","package.citation.title":"Cita","package.citation.desc":"En R, usa citation() para obtener la referencia bibliográfica de la versión instalada.","package.developers.title":"Desarrolladores","package.authors":"Autores","package.maintainers":"Mantenedores del proyecto","package.cran.maintainer":"Mantenedor oficial de CRAN"});
Object.assign(STRINGS.es, {"api.title":"Índice del paquete","api.all":"Todas las funciones","api.lead":"Funciones públicas del paquete con enlaces a su documentación."});
Object.assign(STRINGS.en, {"api.title":"Package index","api.all":"All functions","api.lead":"Public package functions with links to their documentation."});
Object.assign(STRINGS.es, {"guide.qr.title":"Genera códigos QR.","guide.qr.desc":"Puedes generar un QR como imagen y usarlo en Word o en certificados.","guide.qr.note":"Comprueba que los enlaces sean públicos y que el QR se lea en el tamaño final.","guide.cert.export":"Quipu puede exportar certificados como imagen o PDF; revisa el tamaño, la resolución y las fuentes antes de generar un lote."});
Object.assign(STRINGS.en, {"guide.qr.title":"Generate QR codes.","guide.qr.desc":"Generate a QR code image and use it in Word documents or certificates.","guide.qr.note":"Check that links are public and that the QR code scans at its final size.","guide.cert.export":"Quipu can export certificates as images or PDF; check page size, resolution and fonts before generating a batch."});
Object.assign(STRINGS.es, {"api.details":"Abrir referencia completa de funciones","package.reference.title":"Referencia de funciones","package.reference.desc":"Consulta todas las funciones exportadas y sus detalles de uso.","package.reference.link":"Abrir referencia de funciones"});
Object.assign(STRINGS.en, {"api.details":"Open full function reference","package.reference.title":"Function reference","package.reference.desc":"Browse all exported functions and their usage details.","package.reference.link":"Open function reference"});
Object.assign(STRINGS.en, {"nav.package":"Package","package.title":"QuipuDocs","package.lead":"An R package for turning data rows into personalized documents and certificates.","package.version":"Version 0.3.0","package.status":"Published on CRAN · Version 0.3.1 is on GitHub","package.install.title":"Installation","package.install.desc":"Install the CRAN release and load QuipuDocs in R:","package.links.title":"Links","package.cran.title":"View on CRAN","package.cran.desc":"See the official page, the manual and the check results.","package.source.title":"Explore the source code","package.source.desc":"Browse the package files and development history.","package.issues.title":"Report an issue","package.issues.desc":"Report problems or share suggestions to improve QuipuDocs.","package.support.title":"Support the project","package.support.desc":"Contribute ideas, documentation and feedback.","package.apps.title":"More applications","package.apps.desc":"Huito is another R package by Flavio Lozano-Isla and Victor-Hugo Baldera-Chapoñan, focused on label design.","package.license.title":"License","package.license.desc":"QuipuDocs is distributed under the GNU General Public License version 3.","package.license.link":"Read the GPL-3 license","package.citation.title":"Citation","package.citation.desc":"In R, use citation() to retrieve the bibliographic reference for the installed version.","package.developers":"Developers","package.authors":"Authors","package.maintainers":"Project maintainers","package.cran.maintainer":"Official CRAN maintainer"});

Object.assign(STRINGS.es, {"ref.back":"Volver a funciones","ref.note.lang":"La documentación técnica de las funciones está en inglés.","ref.description":"Descripción","ref.usage":"Uso","ref.arguments":"Argumentos","ref.details":"Detalles","ref.value":"Valor devuelto","ref.examples":"Ejemplos","ref.seealso":"Ver también","ref.note":"Nota","ref.references":"Referencias","ref.authors":"Autores"});
Object.assign(STRINGS.en, {"ref.back":"Back to functions","ref.note.lang":"Function reference is written in English.","ref.description":"Description","ref.usage":"Usage","ref.arguments":"Arguments","ref.details":"Details","ref.value":"Value","ref.examples":"Examples","ref.seealso":"See also","ref.note":"Note","ref.references":"References","ref.authors":"Authors"});

(function () {
  'use strict';
  // Match the first viewport to the *actual* sticky header height.
  // Only the home page consumes this CSS custom property.
  if (document.body.dataset.page === 'index') {
    const header = document.querySelector('.site-header');
    if (header) {
      const syncHeaderHeight = () => {
        document.documentElement.style.setProperty(
          '--home-header-height', `${header.getBoundingClientRect().height}px`
        );
      };
      syncHeaderHeight();
      if ('ResizeObserver' in window) {
        new ResizeObserver(syncHeaderHeight).observe(header);
      } else {
        window.addEventListener('resize', syncHeaderHeight, { passive: true });
      }
    }
  }
  const buttons = [...document.querySelectorAll('[data-lang]')];
  const locale = (function(){
    const requested = new URLSearchParams(window.location.search).get('lang');
    if (requested === 'en' || requested === 'es') return requested;
    try { return localStorage.getItem('quipu-site-language') === 'en' ? 'en' : 'es'; } catch (_e) { return 'es'; }
  })();
  function setLanguage(lang) {
    const dict = STRINGS[lang] || STRINGS.es;
    document.documentElement.lang = lang;
    document.querySelectorAll('[data-i18n]').forEach(el => {
      const key = el.getAttribute('data-i18n');
      if (Object.prototype.hasOwnProperty.call(dict, key)) el.textContent = dict[key];
    });
    document.querySelectorAll('[data-i18n-attr]').forEach(el => {
      const [attribute, key] = el.getAttribute('data-i18n-attr').split(':');
      if (attribute && Object.prototype.hasOwnProperty.call(dict, key)) el.setAttribute(attribute, dict[key]);
    });
    buttons.forEach(btn => btn.setAttribute('aria-pressed', String(btn.dataset.lang === lang)));
    try { localStorage.setItem('quipu-site-language', lang); } catch (_e) {}
    const titleKey = document.body.dataset.page || 'index';
    const pageTitles = {index:['Quipu — Datos que toman forma','Quipu — Give data shape'],functions:['Funciones de Quipu','Quipu features'],guides:['Guías de Quipu','Quipu guides'],support:['Apoya Quipu','Support Quipu'],news:['Novedades de Quipu','Quipu news'],package:['Paquete QuipuDocs','QuipuDocs package']};
    if (pageTitles[titleKey] && !document.body.dataset.subpage) document.title = pageTitles[titleKey][lang==='es'?0:1];
    window.dispatchEvent(new CustomEvent('quipu:site-language',{detail:{language:lang}}));
  }
  buttons.forEach(btn => btn.addEventListener('click', () => setLanguage(btn.dataset.lang)));
  setLanguage(locale);
  const menuButton = document.querySelector('.menu-toggle');
  const nav = document.getElementById('site-navigation');
  if (menuButton && nav) {
    menuButton.addEventListener('click', () => {
      const next = menuButton.getAttribute('aria-expanded') !== 'true';
      menuButton.setAttribute('aria-expanded', String(next));
      nav.classList.toggle('is-open', next);
    });
    nav.addEventListener('click', event => {
      if (event.target.closest('a')) { nav.classList.remove('is-open'); menuButton.setAttribute('aria-expanded','false'); }
    });
    document.addEventListener('keydown', event => {
      if (event.key==='Escape') { nav.classList.remove('is-open'); menuButton.setAttribute('aria-expanded','false'); }
    });
  }
  const carousel = document.querySelector('[data-carousel]');
  if (carousel) {
    const slides = [...carousel.querySelectorAll('.carousel-slide')];
    const track = carousel.querySelector('.carousel-track');
    const dots = [...document.querySelectorAll('[data-carousel-dot]')];
    let index=0;
    const render = () => {
      track.style.transform = `translateX(-${index * 100}%)`;
      dots.forEach((dot,i) => dot.setAttribute('aria-current', String(index===i)));
      slides.forEach((slide,i) => {slide.setAttribute('aria-hidden', String(i!==index));
        slide.querySelectorAll('a').forEach(link => link.tabIndex = i===index ? 0 : -1);});
      const status = document.querySelector('.carousel-status');
      if (status) status.textContent = `${index+1} / ${slides.length}`;
    };
    const go = n => { index = (n+slides.length)%slides.length; render(); };
    document.querySelector('[data-carousel-prev]')?.addEventListener('click',()=>go(index-1));
    document.querySelector('[data-carousel-next]')?.addEventListener('click',()=>go(index+1));
    dots.forEach((dot,i)=>dot.addEventListener('click',()=>go(i)));
    carousel.addEventListener('keydown',event => {
      if (event.key==='ArrowRight'){event.preventDefault();go(index+1);}
      if (event.key==='ArrowLeft'){event.preventDefault();go(index-1);}
    });
    let startX=null;
    carousel.addEventListener('pointerdown',event=>{if(event.pointerType==='touch')startX=event.clientX;});
    carousel.addEventListener('pointerup',event=>{
      if(startX===null)return;
      const diff=event.clientX-startX;startX=null;
      if(Math.abs(diff)>50)go(index+(diff<0?1:-1));
    });
    render();
  }
})();
