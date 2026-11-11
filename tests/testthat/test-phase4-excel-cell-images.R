test_that("embedded images follow exact vm-to-richData-to-relationship chain", {
  x <- .phase4_fixture(); on.exit(unlink(x), add = TRUE)
  images <- leer_imagenes_excel(x, "oficios")
  expect_identical(images$source, rep("excel", 3))
  expect_identical(images$cell, c("B2", "B3", "B4"))
  expect_identical(basename(images$media_part), c("image3.png", "image1.png", "image2.png"))
  expect_identical(images$row, 2:4)
  expect_identical(images$column, rep(2L, 3))
  expect_identical(images$status, rep("available", 3))
  expect_true(all(is.na(images$local_path)))
  expect_true(all(grepl("oficios!B", images$resource_id, fixed = TRUE)))
  expect_identical(attr(images, "excel_range"), "A1:B4")
  expect_equal(nrow(leer_imagenes_excel(x, "vacia")), 0)
})

test_that("on-demand extraction selects the right original image regardless of file order", {
  x <- .phase4_fixture(); on.exit(unlink(x), add = TRUE)
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache), add = TRUE)
  images <- leer_imagenes_excel(x, "oficios", extraer = TRUE, cache_dir = cache)
  expect_identical(images$status, rep("ok", 3))
  expect_identical(images$mime, rep("image/png", 3))
  expect_identical(images$width, c(13L, 11L, 12L))
  expect_identical(images$height, c(23L, 21L, 22L))
  expect_true(all(file.exists(images$local_path)))
  images2 <- leer_imagenes_excel(x, "oficios", extraer = TRUE, cache_dir = cache)
  expect_identical(images2$local_path, images$local_path)
})

test_that("leer_datos retains rows with only embedded images and no data loss", {
  x <- .phase4_fixture(); on.exit(unlink(x), add = TRUE)
  tabla <- leer_datos(x, "oficios")
  expect_identical(nrow(tabla), 3L)
  expect_identical(tabla$nombre[1:2], c("Ana", "Luis"))
  expect_true(is.na(tabla$nombre[[3L]]))
  expect_true(all(is.na(tabla$imagen)))
  metadata <- attr(tabla, "chasqui_embedded_images")
  expect_identical(metadata$data_row, 1:3)
  expect_identical(attr(tabla, "chasqui_excel_rows"), 2:4)
  expect_identical(nrow(leer_datos(x, "vacia")), 1L)
})

test_that("missing or unsafe Excel resources fail closed without mapping by filename", {
  x <- .phase4_fixture(); on.exit(unlink(x), add = TRUE)
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache), add = TRUE)
  expect_error(leer_imagenes_excel(x, extraer = TRUE, cache_dir = tempdir()), "cache")
  expect_error(leer_imagenes_excel(tempfile(fileext = ".xlsx")), "not found")
  expect_identical(.xlsx_ruta_relativa("xl/richData/richValueRel.xml", "../media/image1.png"),
                   "xl/media/image1.png")
  expect_true(is.na(.xlsx_ruta_relativa("xl/richData/richValueRel.xml", "../../../../secret.png")))
  expect_true(is.na(.xlsx_ruta_relativa("xl/richData/richValueRel.xml", "https://evil.example/a.png")))
  expect_true(is.na(.xlsx_ruta_relativa("xl/richData/richValueRel.xml", "../media/../../secret.png")))
  expect_true(.xlsx_columna_indice("XFD1048576") == 16384L)
  expect_true(is.na(.xlsx_columna_indice("XFE1")))
})


test_that("legacy richValue with explicit image type also maps exact cells", {
  x <- .phase4_fixture(legacy = TRUE); on.exit(unlink(x), add = TRUE)
  cache <- crear_cache_imagenes(); on.exit(limpiar_cache_imagenes(cache), add = TRUE)
  images <- leer_imagenes_excel(x, "oficios", extraer = TRUE, cache_dir = cache)
  expect_identical(images$cell, c("B2", "B3", "B4"))
  expect_identical(images$status, rep("ok", 3))
  expect_identical(images$width, c(13L, 11L, 12L))
})


test_that("ordinary Excel files and image URLs retain the original data behavior", {
  archivo <- tempfile(fileext = ".xlsx")
  on.exit(unlink(archivo), add = TRUE)
  writexl::write_xlsx(data.frame(nombre = c("Ana", "Luis"),
                                   imagen = c("https://example.org/a.png", "")), archivo)
  expect_equal(nrow(leer_imagenes_excel(archivo)), 0L)
  d <- leer_datos(archivo)
  expect_identical(nrow(d), 2L)
  expect_true(is.null(attr(d, "chasqui_embedded_images")))
  expect_identical(d$imagen[[1L]], "https://example.org/a.png")
})
