# Read a Quipu mapping configuration from JSON

Loads version 2 mapping entries and restores design elements using the
element parsers from `certificate_design.R`. Does not accept legacy
configuration property names or source types.

## Usage

``` r
read_mapping_config(file)
```

## Arguments

- file:

  Path of the JSON settings file.

## Value

A list containing `mapping` and `elements`.

## Examples

``` r
mapping <- list(name = list(origin = "manual", value = "Ana"))
path <- tempfile(fileext = ".json")
save_mapping_config(mapping, file = path)
read_mapping_config(path)
#> $mapping
#> $mapping$name
#> $mapping$name$origin
#> [1] "manual"
#> 
#> $mapping$name$value
#> [1] "Ana"
#> 
#> 
#> 
#> $elements
#> list()
#> 
```
