# Revisa que los datos tengan las columnas que pide la plantilla

Revisa que los datos tengan las columnas que pide la plantilla

## Usage

``` r
validar_datos(datos, campos)
```

## Arguments

- datos:

  data.frame

- campos:

  campos de la plantilla (ver
  [`campos_plantilla()`](https://vyxugo.github.io/chasqui/reference/campos_plantilla.md))

## Value

lista con `ok`, `faltan` (campos sin columna) y `sobran` (columnas sin
uso)
