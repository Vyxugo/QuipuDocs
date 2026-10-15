# Shiny app

``` r

library(chasqui)
chasqui_app()
```

The app has two steps and a help tab. Its look follows the Tocapu app of
the huito package.

1.  **Data**: load an Excel, CSV or Google Sheets table, paste cells, or
    type the table by hand. This step is optional.
2.  **Template & generate**: choose a Word template or a background
    image. For every field choose a column, today’s date, a calendar
    date or a typed value. The preview updates as you change things.

The interface adapts to what you load. For example, the QR size box only
appears when the Word template has a `{{qr_...}}` field, and QR elements
in image certificates are added only if you add them.
