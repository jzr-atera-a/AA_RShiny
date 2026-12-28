file.info("C:/101_Code/R/A_BusinessOperationsSuite/AteraOperationsHub_R.zip")$mtime

setwd("C:/101_Code/R/A_BusinessOperationsSuite"); 


shiny::runApp("C:/101_Code/R/A_BusinessOperationsSuite/AteraOperationsHub_R", launch.browser = TRUE)

shiny::runApp("C:/101_Code/R/A_BusinessOperationsSuite/AteraOperationsHub_R")

# for business op suite
base <- "C:/101_Code/R/A_BusinessOperationsSuite"; dst <- file.path(base, "AteraOperationsHub_R"); keep <- file.path(base, "_hub_data_keep"); if (dir.exists(file.path(dst, "_hub_data"))) file.rename(file.path(dst, "_hub_data"), keep); unlink(dst, recursive = TRUE, force = TRUE); unzip(file.path(base, "AteraOperationsHub_R.zip"), exdir = dst, overwrite = TRUE); if (dir.exists(keep)) file.rename(keep, file.path(dst, "_hub_data")); head(list.files(dst), 8)
options(keep.source = FALSE); shiny::runApp("C:/101_Code/R/A_BusinessOperationsSuite/AteraOperationsHub_R", launch.browser = TRUE)

# for tec docs
base <- "C:/101_Code/R/Education Degrees/ITESM IMT"; dst <- file.path(base, "TEC_IMT_Course_App"); keep <- file.path(base, "_tec_extracted_keep"); stopifnot(file.exists(file.path(base, "TEC_IMT_Course_App.zip"))); if (dir.exists(file.path(dst, "data", "extracted"))) file.rename(file.path(dst, "data", "extracted"), keep); unlink(dst, recursive = TRUE, force = TRUE); stopifnot(!dir.exists(dst)); unzip(file.path(base, "TEC_IMT_Course_App.zip"), exdir = dst, overwrite = TRUE); if (dir.exists(keep)) file.rename(keep, file.path(dst, "data", "extracted")); if (!requireNamespace("qpdf", quietly = TRUE)) install.packages("qpdf"); head(list.files(dst), 8)
options(keep.source = FALSE); setwd("C:/101_Code/R/Education Degrees/ITESM IMT/TEC_IMT_Course_App"); shiny::runApp(getwd(), launch.browser = TRUE)