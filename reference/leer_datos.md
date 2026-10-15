# Lee los destinatarios desde Excel, CSV o Google Sheets

Todo se lee como texto para no perder ceros ("0190") ni formatos. Las
fechas reales de Excel se convierten a "13 de octubre de 2026".

## Usage

``` r
leer_datos(fuente, hoja = 1, privada = FALSE)
```

## Arguments

- fuente:

  ruta a .xlsx/.xls/.csv o URL de Google Sheets

- hoja:

  nombre o numero de hoja

- privada:

  si es TRUE, abre el inicio de sesion de Google (hojas privadas)

## Value

data.frame con una fila por documento
