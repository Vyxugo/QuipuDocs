% Generated from R/docx_documentacion.R — Fase 7
\name{docx_a_pdf}
\alias{docx_a_pdf}
\title{Convert DOCX files to PDF with dxpdf}
\usage{docx_a_pdf(archivos, dir_salida = dirname(archivos[1]),
  motor = "auto", soffice = NULL, permitir_word = FALSE, word_timeout = NULL)}
\arguments{\item{archivos}{DOCX paths.}
\item{dir_salida}{Output folder.}
\item{motor}{"auto" or "dxpdf". Former engines are rejected.}
\item{soffice}{Historical argument, ignored.}
\item{permitir_word}{Historical argument, ignored.}
\item{word_timeout}{Historical argument, ignored. Set option quipu.dxpdf_timeout instead.}}
\value{Paths of successfully converted PDF files.}
\description{Converts DOCX with dxpdf. Microsoft Word automation and LibreOffice are no longer used.}
