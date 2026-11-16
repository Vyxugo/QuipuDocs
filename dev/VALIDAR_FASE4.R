# Chasqui Phase 4: validate a REAL Excel workbook saved by Microsoft Excel.
# Edit this path and worksheet to the workbook containing in-cell pictures.
archivo <- "CAMBIAR_POR_RUTA_DEL_ARCHIVO_CON_IMAGENES.xlsx"
hoja <- 1

# Metadata-only scan, no photos downloaded or extracted:
imagenes <- chasqui::leer_imagenes_excel(archivo, hoja = hoja)
print(imagenes[, c("sheet", "cell", "row", "column", "media_part", "status")])

# Check that data rows, including image-only rows, remain aligned:
datos <- chasqui::leer_datos(archivo, hoja = hoja)
print(attr(datos, "chasqui_excel_rows"))
print(attr(datos, "chasqui_embedded_images"))

# Extract safely on demand, and clean up when done:
cache <- chasqui::crear_cache_imagenes()

recursos <- chasqui::leer_imagenes_excel(archivo, hoja = hoja,
                                        extraer = TRUE, cache_dir = cache)
print(recursos[, c("cell", "media_part", "mime", "width", "height", "status", "error")])

chasqui::limpiar_cache_imagenes(cache)
