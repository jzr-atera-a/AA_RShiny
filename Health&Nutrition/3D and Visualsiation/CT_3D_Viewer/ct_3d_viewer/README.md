# CT 3D Viewer

Loads a folder of CT slices (DICOM), shows every layer, and rebuilds the anatomy in 3D.
The look follows the Bambulab A1 dashboard, and models can be saved as STL for 3D printing.

## Start

1. Unzip the folder and open `app.R` in RStudio.
2. First time only: run `source("install_packages.R")`.
3. Press **Run App**.

## Use

1. **Load Scan**: choose the folder with all the slices (or upload the files or a ZIP).
   File names and order do not matter; layers are placed using the positions stored in the files.
2. If the study has several series (axial, coronal, sagittal), pick one. The one with the most layers opens first.
3. **Layer Explorer**: slide or play through the layers in any of three directions.
   Click a point to move all views to it.
4. **All Layers**: thumbnails of the whole series.
5. **3D View**: skin, bone or any density range; show a layer inside the model; cut it open; save STL.

## Good to know

- Everything runs on your own computer. Patient details stay hidden unless you tick the box in Scan Details.
  The face itself can identify a person: treat skin models and images as patient data.
- Allow about 1 GB of free memory per 500 slices, plus 1 GB to work with.
- Compressed DICOM files are not read. The Log lists any skipped file and why.
- **Detail: High** is slower but better for printing. The STL is always the whole model, even if the view is cut open.
- For viewing and 3D printing only. Not a medical device, not for diagnosis.

## Files

- `app.R`: screens and controls
- `R/ct_core.R`: DICOM reading, volume building, 3D surfaces, STL export
- `www/style.css`: colours and layout
