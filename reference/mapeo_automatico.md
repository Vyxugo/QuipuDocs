# Propone de que columna sale cada campo

Si hay una columna con el mismo nombre (sin importar mayusculas ni
tildes) se usa; si no, el campo queda para escribirlo a mano. Un campo
QR (`{{qr_...}}`) sin columna propia toma la columna `enlace`, `link` o
`url` si existe.

## Usage

``` r
mapeo_automatico(campos, columnas = NULL)
```

## Arguments

- campos:

  campos de la plantilla

- columnas:

  nombres de las columnas de la tabla (puede ser NULL)

## Value

vector con nombre: por campo, el nombre de la columna o `"__manual__"`
