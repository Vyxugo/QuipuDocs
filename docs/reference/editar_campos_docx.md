# Cambia los campos de una plantilla Word: renombrar, quitar o agregar

Crea una copia del Word con los cambios y deja la original intacta.

## Usage

``` r
editar_campos_docx(
  plantilla,
  salida,
  renombrar = NULL,
  quitar = NULL,
  agregar = NULL
)
```

## Arguments

- plantilla:

  ruta al .docx de partida

- salida:

  ruta del .docx nuevo

- renombrar:

  vector con nombre: `c(fecha = "lugar")` cambia `{{fecha}}` por
  `{{lugar}}`

- quitar:

  campos que se borran del documento (`c("expediente")`)

- agregar:

  lista `list(buscar = "Chachapoyas,", campo = "ciudad")`: cada vez que
  aparece ese texto en el Word se cambia por `{{ciudad}}`

## Value

lista con `salida` y `cambios` (cuantas veces se modifico algo)
