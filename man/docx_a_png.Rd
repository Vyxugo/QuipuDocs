% Generated from R/docx_documentacion.R — Fase 7
\name{docx_a_png}
\alias{docx_a_png}
\title{Render the first DOCX page as PNG using dxpdf}
\usage{docx_a_png(archivo, dir_salida = dirname(archivo))}
\arguments{\item{archivo}{One DOCX path.}
\item{dir_salida}{Output directory.}}
\value{PNG file path or an explicit error.}
\description{Uses dxpdf to create a PDF, then pdftoppm or magick to rasterize its first page.}
