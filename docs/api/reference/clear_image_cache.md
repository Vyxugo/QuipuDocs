# Remove a private image cache

Deletes a cache directory previously created by
[`create_image_cache()`](https://vyxugo.github.io/QuipuDocs/api/reference/create_image_cache.md).
Directories outside the current R session's temporary directory are
never removed, even if they contain a matching cache marker.

## Usage

``` r
clear_image_cache(cache_dir)
```

## Arguments

- cache_dir:

  A directory returned by
  [`create_image_cache()`](https://vyxugo.github.io/QuipuDocs/api/reference/create_image_cache.md).

## Value

Invisibly returns `TRUE` when the cache has been removed.
