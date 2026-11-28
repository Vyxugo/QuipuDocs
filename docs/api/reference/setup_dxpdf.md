# Prepare Python and dxpdf for Word-to-PDF conversion

Uses reticulate and uv in a separate R process to download a compatible
Python and a tested dxpdf version into a managed environment. This
operation requires internet access on first use. It never installs into
the user's system Python or runs automatically during installation of
the R package.

## Usage

``` r
setup_dxpdf(timeout = 600)
```

## Arguments

- timeout:

  Maximum number of seconds allowed for the installation.

## Value

The absolute path of the verified Python interpreter, invisibly.
