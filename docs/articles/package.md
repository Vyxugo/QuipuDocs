# Package

**Chasqui** is an open-source R package that creates one document for
each row of a spreadsheet. The name comes from the *chasquis*, the relay
messengers of the Inca empire, who carried each message to its recipient
(Figure 1 in the original idea: one row, one messenger, one document).

## Problem

Writing dozens of letters, official documents or certificates by hand is
slow and error-prone: names, positions, dates and numbers must be copied
one by one into a Word file or an image.

## Alternative

With chasqui you design **one template** and keep the changing data in
**one table**:

1.  **Data**: an Excel, CSV or Google Sheets table (one row = one
    document), or a table typed by hand.
2.  **Template**: a Word file with `{{fields}}`, or a background image
    with text and QR codes.
3.  **Generate**: Word, PDF or PNG files, all together in a `.zip`.

``` r

library(chasqui)
chasqui_app()
```

Fields can come from a column, from today’s date, from a calendar date
or from a value typed by hand.
