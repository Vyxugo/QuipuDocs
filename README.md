# Quipu

**Quipu** es un paquete de R con una aplicación Shiny para generar documentos de Word,
PDF y certificados a partir de plantillas y tablas de datos. Una fila puede producir
un documento. Admite campos `{{nombre}}`, imágenes y códigos QR; también incluye
un editor visual de certificados.

**Estado de desarrollo:** identidad visual de la Fase 6 aplicada y
consolidación del motor PDF de la Fase 7. Los archivos Word siguen siendo
plantillas editables; el único motor de DOCX a PDF es **dxpdf**. La interfaz y las funciones recomendadas utilizan la marca Quipu.

## Abrir la versión local en RStudio

Extrae el ZIP del proyecto para obtener la carpeta `quipu/` y abre `quipu.Rproj`.
Desde la raíz del proyecto, ejecuta:

```r
pkgload::load_all(".")
testthat::test_local(".")
quipu()  # Usa el navegador predeterminado del sistema
```

Puedes inspeccionar la aplicación sin iniciar un servidor:

```r
app <- quipu(ejecutar = FALSE)
```

Al detenerla, RStudio recupera el control. La dirección `127.0.0.1` es local,
no publica la aplicación en Internet. `quipu()` admite `launch.browser = FALSE`
si necesitas impedir la apertura automática del navegador.

### Instalar el paquete desde la carpeta

Para trabajar con una instalación de Quipu (en lugar de `pkgload::load_all`):

```r
install.packages("pak")  # Solo si todavía no tienes pak
pak::local_install(".")
library(quipu)
quipu()
```

**Repositorio de Quipu:** `https://github.com/Vyxugo/quipu`. Este ZIP representa
una copia de desarrollo; para publicar una versión en GitHub, confirma que el
repositorio contiene exactamente la versión probada.

## Procedimiento básico

1. **Datos:** importa Excel o CSV, conecta Google Sheets, pega una tabla o crea
   registros manualmente.
2. **Plantilla:** selecciona un DOCX con campos `{{campo}}` o una imagen de fondo
   para un certificado.
3. **Asignación:** relaciona cada campo con una columna, una fecha o un valor
   manual. Elige «Text», «QR code» o «Image» para cada campo de Word.
4. **Previsualización y exportación:** revisa el resultado y genera documentos
   individuales o por lotes.

El nombre del recurso que devuelve los archivos de ejemplo se conserva como
`quipu_ejemplos()`:

```r
library(quipu)
ej    <- quipu_ejemplos()
datos <- leer_datos(file.path(ej, "datos_ejemplo.xlsx"), hoja = "oficios")
plant <- file.path(ej, "oficio_invitacion.docx")

cp    <- campos_plantilla(plant)
m     <- lapply(stats::setNames(cp, cp),
                function(x) list(origen = "columna", valor = x))
tabla <- mapear_datos(datos, cp, m)

generar_lote(tabla, plant, "salida", formatos = c("docx", "pdf"),
             patron_nombre = "Oficio_{{numero}}_{{nombre}}", comprimir = TRUE)
```

## Imágenes y QR en DOCX

Los marcadores `{{qr_enlace}}` pueden renderizarse como QR a partir de enlaces
en los datos. Los campos de tipo imagen admiten archivos locales, URLs HTTPS directas y
archivos de Google Drive compartidos públicamente (acceso **Cualquier persona
con el enlace: Lector**). Los archivos privados de Drive no se descargan
mediante la sesión de Google Sheets. Además se admiten URLs HTTPS
de imagen compatibles, y pueden utilizar imágenes insertadas en celdas de Excel
cuando están soportadas. El ajuste de ancho en centímetros se utiliza para
imágenes fuera de figuras.

Las figuras compatibles de Word permiten QR o imágenes dinámicas. La
previsualización PDF usa una adaptación de la copia temporal para representar
rectángulos dinámicos cuando el convertidor PDF lo necesita; **no modifica la
plantilla DOCX original ni cambia el DOCX de exportación**.

Las imágenes de Google Sheets introducidas mediante URLs HTTPS escritas como
texto están soportadas. Las imágenes `CellImage` nativas, flotantes y las
fórmulas `=IMAGE(...)` no forman parte del flujo Shiny soportado actualmente.

## Conversión PDF y vista previa

- **Word:** DOCX y PDF. La conversión a PDF utiliza exclusivamente dxpdf instalado
  en Python. Quipu no ejecuta Microsoft Word COM ni LibreOffice.
- **Certificate:** PNG, JPG y PDF. El PDF se compone desde el certificado
  renderizado y no requiere dxpdf; el DPI editable empieza en 300.
- El visor Word PDF persistente conserva página, zoom y desplazamiento cuando
  se vuelve a generar el PDF; el visor original de Chrome sigue disponible.
  Para instalar PDF.js sin Internet durante la ejecución usa
  `Rscript dev/instalar_pdfjs_visor.R` mientras haya conexión.
- `docx_a_png()` convierte primero a PDF usando dxpdf y rasteriza su primera
  página con `pdftoppm` o con la lectura PDF de `magick`.
- `detectar_motor_pdf("word")` y `detectar_motor_pdf("libreoffice")` ya no
  habilitan esos motores. Los argumentos históricos de `docx_a_pdf()` siguen
  presentes para facilitar la migración, pero seleccionar un motor retirado
  produce un error explícito.

Para verificar dxpdf en Windows, abre **Word → Settings → Detect dxpdf** y
**Test dxpdf**. El resultado real debe comprobarse con tus plantillas Word,
QR, imágenes de Drive y exportaciones por lotes.

## Funciones públicas principales

| Función | Uso |
|---|---|
| `quipu()` | Abrir la aplicación local |
| `quipu_ejemplos()` | Localizar/copiar los ejemplos integrados |
| `leer_datos()`, `datos_desde_texto()` | Importar datos |
| `campos_plantilla()`, `editar_campos_docx()` | Inspeccionar y editar campos Word |
| `mapeo_automatico()`, `mapear_datos()` | Asignar valores a campos |
| `guardar_config()`, `leer_config()` | Guardar configuraciones |
| `generar_qr()`, `rellenar_docx()` | Crear QR y rellenar DOCX |
| `generar_lote()`, `generar_uno()` | Generar documentos |
| `docx_a_pdf()`, `docx_a_png()` | Conversión dxpdf y rasterización de primera página |
| `diseno_imagen()`, `renderizar_imagen()` | Componer certificados |

Los campos automáticos incluyen `{{hoy}}` (fecha actual en español) y `{{n}}`
(número de fila).

## Compatibilidad y respaldo

La configuración de conversión PDF no necesita rutas de motores retirados.
Las credenciales locales de Google y algunos identificadores internos de compatibilidad
se conservan para evitar romper instalaciones existentes. La carpeta `docs/` contiene exclusivamente el sitio estático preparado
para GitHub Pages; consulta `dev/FASE7_ENTREGA2_GITHUB_PAGES.md`.
**No elimines ni cambies esas rutas manualmente.** Los criterios de
compatibilidad se detallan en `dev/FASE7_ENTREGA1_DXPDF_DOCUMENTACION.md`.

La antigua aplicación independiente de `deploy/` fue retirada de esta copia
de desarrollo. El punto de entrada vigente es `quipu()` con `inst/app/`.

## Página web y documentación de Quipu

La página pública está desarrollada con HTML, CSS y JavaScript propios en `docs/`.
No utiliza la apariencia predeterminada de `pkgdown`. Incluye:

- `docs/index.html`: presentación visual del proyecto.
- `docs/funciones.html`: módulos, formatos y limitaciones actuales.
- `docs/guias.html`: primeros pasos, datos, Word, certificados y QR.
- `docs/apoyar.html`: información de colaboración y donaciones voluntarias (todavía sin enlace de pago habilitado).

Las cinco guías técnicas originales del paquete se mantienen en `vignettes/`.
`pkgdown/` puede seguir utilizándose para documentación técnica en una carpeta de salida **separada**: no ejecutar `pkgdown::build_site()` hacia `docs/`, pues sobrescribiría la página personalizada.

Para publicar la web: fusiona la versión revisada en `main` y configura GitHub Pages desde `main` / `docs`. El sitio estático no requiere un workflow de generación de pkgdown. Consulta `dev/WEB_QUIPU_PUBLICACION.md`.

## Autores

- **Victor-Hugo Baldera-Chapoñan**, autor y mantenedor ([ORCID](https://orcid.org/0009-0003-4321-7103)).
- **Flavio Lozano-Isla**, autor ([ORCID](https://orcid.org/0000-0002-0714-669X)), creador de [huito](https://huito.inkaverse.com/).
- **Yoel Diaz-Saucedo**, autor ([ORCID](https://orcid.org/0009-0003-9765-136X)).

El código se distribuye bajo licencia GPL-3. Los detalles técnicos de DXPDF
se describen en `dev/FASE7_ENTREGA1_DXPDF_DOCUMENTACION.md`.
