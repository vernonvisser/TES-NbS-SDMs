# TES_NbS_SDMs

Species distribution models for the plant species underpinning nature-based
solutions (NbS) in southern Africa, and the post-processing that turns them
into option-space, turnover and null-model results for a manuscript in
preparation.

Part of the TES-NbS project (SEEC / ACDI, University of Cape Town).

---

## ⚠️ Before you push anything

A live GBIF password was committed to this repository in
`Code/GBIF_species_list.R` and `Code/GBIF_occ_download.R`. Read
[`docs/SECURITY.md`](docs/SECURITY.md) before pushing, making the repository
public, or minting a Zenodo DOI.

---

## Repository layout

This repository holds **code only**. The data stays in Dropbox and is wired in
with directory junctions, so every relative path in the scripts works
unchanged.

```
TES_NbS_SDMs/
  Code/                tracked — analysis scripts
  docs/                tracked — the plan and reference documentation
  .claude/             tracked — Claude Code settings, commands, agents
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

## Setting up on a new machine

### 1. Clone

```bash
git clone https://github.com/vernonvisser/TES_NbS_NbS.git
cd TES_NbS_NbS
```

Keep it **outside** Dropbox, OneDrive, Google Drive or iCloud. Short paths help
on Windows (`C:\repos\...` rather than a deep home directory).

### 2. Recreate the junctions

Junctions are filesystem links, not files, so git does not carry them. Nothing
runs until they exist.

Windows (PowerShell, no administrator rights needed):

```powershell
$P = "C:\Users\Vernon\Dropbox\Work\SEEC\Research\TES_NbS"
New-Item -ItemType Junction -Path .\Data        -Target "$P\Data"
New-Item -ItemType Junction -Path .\Output      -Target "$P\Output"
New-Item -ItemType Junction -Path .\spatialData -Target "$P\spatialData"
```

Linux (CHPC, Google Cloud):

```bash
P=/mnt/lustre/users/vvisser/TES_NbS
ln -s "$P/Data" Data
ln -s "$P/Output" Output
ln -s "$P/spatialData" spatialData
```

Verify:

```bash
ls Output/Table_species_information.csv    # should exist
```

### 3. Credentials

Copy `.Renviron.example` to `.Renviron` at the repository root and fill in your
own values. `.Renviron` is gitignored. R reads it automatically at startup.

```
GBIF_USER=yourusername
GBIF_PWD=yourpassword
GBIF_EMAIL=you@example.com
```

Scripts read these with `Sys.getenv("GBIF_PWD")`. Never hard-code them.

### 4. R packages

Most scripts call `pacman::p_load(...)`, which installs what is missing on
first run. The main dependencies are `terra`, `sf`, `tidyverse`, `Matrix`,
`furrr`, `maxnet`, `covsel`, `blockCV`, `rgbif`, `BIEN` and `kewr`.

```r
install.packages("pacman")
```

## Running the analysis

Work from the repository root (see `CLAUDE.md` for the two exceptions):

```r
source("Code/Null_model_pool_size.R")
```

See [`docs/CODEMAP.md`](docs/CODEMAP.md) for what each script does and which
are live rather than historical.

## Working on this with Claude Code

```bash
cd /path/to/TES_NbS_NbS
claude
```

`CLAUDE.md` is loaded automatically and points at the rest of the
documentation. Custom commands are available:

| Command | What it does |
|---|---|
| `/null-model` | Run or re-run the pool-size null model, with the pre-flight checks |
| `/audit-numbers` | Check a number in the manuscript against the files that produced it |
| `/figure-family` | Regenerate a complete family of rasters or a figure |
| `/plan-check` | Re-read the plan and report where the work actually stands |

A `methods-reviewer` subagent is available for adversarial review of an
analysis or a passage of the manuscript.

## Why the code is not in Dropbox

Dropbox syncs `.git` internals mid-operation and can corrupt history, and it
produced the `conflicted copy` files that made it impossible to tell which
version of a script was canonical. History lives here; bulk data lives in
Dropbox; neither touches the other.

## Citation

Not yet released. A Zenodo DOI will be minted at manuscript submission — see
the release checklist in [`docs/SECURITY.md`](docs/SECURITY.md).
