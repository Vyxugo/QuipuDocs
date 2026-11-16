% Generated from R/docx_documentacion.R — Fase 7
\name{detectar_motor_pdf}
\alias{detectar_motor_pdf}
\title{Detect dxpdf for DOCX-to-PDF conversion}
\usage{detectar_motor_pdf(motor = "auto", soffice = NULL, permitir_word = FALSE)}
\arguments{\item{motor}{"auto" or "dxpdf", legacy engine names return an empty string.}
\item{soffice}{Historical argument, ignored.}
\item{permitir_word}{Historical argument, ignored.}}
\value{"dxpdf" if available in Python, otherwise an empty string.}
\description{Only dxpdf is supported. Microsoft Word and LibreOffice conversion is retired.}
