# TES_NbS_SDMs

Species distribution models for the plant species underpinning nature-based
solutions in southern Africa, and the post-processing that turns them into
option-space, turnover and null-model results.

## Repository layout

This repository holds **code only**. The data stays in Dropbox and is wired in
with Windows directory junctions, so every relative path in the scripts works
unchanged.

```
TES_NbS_SDMs/
  Code/                tracked - analysis scripts
  TES_NbS_SDMs.Rproj   tracked
  Data/                junction -> Dropbox (not tracked)
  Output/              junction -> Dropbox (not tracked)
  spatialData/         junction -> Dropbox (not tracked)
```

Junction target: `C:\Users\Vernon\Dropbox\Work\SEEC\Research\TES_NbS`

Nothing under `Data/`, `Output/` or `spatialData/` is tracked. The model
summary tables (`Summary_AUC_Boyce.csv`, `Table_species_information.csv`) live
in Dropbox and are destined for the Zenodo deposit; copy them into a tracked
`provenance/` folder here if you want them versioned.

## Running the analysis

Open `TES_NbS_SDMs.Rproj` in RStudio and work from the repository root:

```r
source("Code/Null_model_pool_size.R")
```

## Recreating the junctions on another machine

Junctions are filesystem links, not files, so git does not carry them. After
cloning, recreate them (no administrator rights needed):

```powershell
New-Item -ItemType Junction -Path .\Data        -Target "<project folder>\Data"
New-Item -ItemType Junction -Path .\Output      -Target "<project folder>\Output"
New-Item -ItemType Junction -Path .\spatialData -Target "<project folder>\spatialData"
```

On Linux (CHPC, Google Cloud) use symlinks instead:

```bash
ln -s /path/to/Data Data
```

## Why the code is not in Dropbox

Dropbox syncs `.git` internals mid-operation and can corrupt history, and it
produced the `conflicted copy` files that made it impossible to tell which
version of a script was canonical. History lives here; bulk data lives in
Dropbox; neither touches the other.