# Aplica el mapeo y devuelve la tabla lista para generar

Aplica el mapeo y devuelve la tabla lista para generar

## Usage

``` r
mapear_datos(datos, campos, mapeo)
```

## Arguments

- datos:

  data.frame leido con
  [`leer_datos()`](https://vyxugo.github.io/chasqui/reference/leer_datos.md)
  (o NULL si todo se escribe a mano)

- campos:

  campos de la plantilla

- mapeo:

  lista con nombre (un elemento por campo). Cada elemento es
  `list(origen = "columna", valor = "NombreColumna")` o
  `list(origen = "manual", valor = "texto fijo")` o
  `list(origen = "hoy")` (fecha de hoy en espanol).

## Value

data.frame con una columna por campo. Si ningun campo usa columnas,
devuelve una sola fila (documento unico).
