# -------------------------------------------------------------------------
# Chasqui-----------------------------------------------------------------
# -------------------------------------------------------------------------
#> open https://github.com/Vyxugo/chasqui
#> authors .:  Victor-Hugo Baldera Chapoñan and Flavio Lozano-Isla 
#> date .: 2026-10-15
# -------------------------------------------------------------------------
# -------------------------------------------------------------------------
# setup.R ---------------------------------------------------------------
# -------------------------------------------------------------------------

cran <- c(
  "devtools",
  "shiny",
  "bslib",
  "DT",
  "magick",
  "jsonlite",
  "readxl",
  "writexl",
  "googlesheets4",
  "qrcode",
  "xml2",
  "zip"
)

git <- c("Vyxugo/chasqui")

suppressPackageStartupMessages({
  
  for (pkg in cran) { 
    if( !require(pkg, character.only = TRUE) ) {
      install.packages(pkg)
      library(pkg, character.only = TRUE)
    } 
  }
  
  for (pkg in git) { 
    if( !require(sub(".*/", "", pkg), character.only = TRUE) ) {
      devtools::install_github(pkg, upgrade = TRUE)
      library(sub(".*/", "", pkg), character.only = TRUE)
    } 
  }
  
  remove(cran, git, pkg)
  
})

# -------------------------------------------------------------------------
# Chasqui end code---------------------------------------------------------
# -------------------------------------------------------------------------
