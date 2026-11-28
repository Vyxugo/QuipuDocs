# Access the example files included with Quipu

Returns the installation path of the example templates, or copies them
to a selected directory. Copying can overwrite files with matching
names.

## Usage

``` r
quipu_examples(destination = NULL)
```

## Arguments

- destination:

  An optional destination directory. If `NULL`, the installed examples
  directory is returned without copying files.

## Value

The example directory path. A copied destination is returned invisibly.

## Examples

``` r
quipu_examples()
#> [1] "C:/Users/ceigras/AppData/Local/Temp/RtmpSCViBy/temp_libpath28603b9020b9/QuipuDocs/templates"
```
