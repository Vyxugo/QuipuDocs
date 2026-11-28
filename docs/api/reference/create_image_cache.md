# Create a private image cache

Creates a temporary directory for image resources belonging to one Shiny
session or document generation job. Image downloads remain explicit and
are not performed when a cache is created.

## Usage

``` r
create_image_cache()
```

## Value

The path to a new private temporary directory.

## Details

The caller is responsible for removing the directory with
[`clear_image_cache()`](https://vyxugo.github.io/QuipuDocs/api/reference/clear_image_cache.md)
when the session or job finishes.
