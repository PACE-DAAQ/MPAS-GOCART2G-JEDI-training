---
title: MPAS-GOCART2G-JEDI hands-on tutorial
short_title: Overview
---

Website: <https://pace-daaq.github.io/MPAS-GOCART2G-JEDI-training/>

This tutorial shows how to assimilate **aerosol optical depth (AOD)** observations into the
**MPAS-GOCART2G** aerosol forecast model with the **JEDI** data-assimilation system on NCAR's Derecho supercomputer.
It is written for students and new users: no prior experience with data assimilation is assumed.

## The pieces

| Name | What it is |
|---|---|
| **MPAS** | Model for Prediction Across Scales: a global atmosphere model built on an unstructured (Voronoi) mesh |
| **GOCART2G** | The NASA aerosol module coupled to MPAS. It predicts 20 aerosol species: dust (5 sizes), sea salt (5 sizes), black, organic and brown carbon, sulfate and nitrate (3 sizes) |
| **JEDI** | Joint Effort for Data assimilation Integration: a model-agnostic DA framework from JCSDA |
| **PACE** | NASA's Plankton, Aerosol, Cloud, ocean Ecosystem satellite (OCI, HARP2 and SPEXone instruments), our main source of AOD |

## How it fits together

```text
  raw AOD files ──► IODA converter ──► IODA obs file ─┐
                                                      ├──►  JEDI  ──►  analysis  ──►  MPAS-GOCART2G forecast ──┐
  MPAS-GOCART2G 6-h forecast (background) ────────────┘    (UFO: H(x), filters;                                 │
                                                             SABER: B; oops: 3DVar / 3DEnVar)                   │
       ▲                                                                                                        │
       └────────────────────────────────────────────── next cycle ─────────────────────────────────────────────┘
```

## Road map

| Section | You will learn to … |
|---|---|
| [Use the existing build](setups/existing_build.md) | set up your environment with the mpas-bundle build that already exists on Derecho |
| [Build your own](setups/derecho.md) | (optional) build **PACE-DAAQ/mpas-bundle** (JEDI + MPAS-GOCART2G) yourself |
| [IODA and converters](obs/ioda_format_converters.ipynb) | understand the IODA observation format and convert PACE, VIIRS, MODIS, AERONET and CALIOP aerosol data |
| [UFO and H(x)](ufo/hofx_aod.md) | simulate AOD from the model with CRTM, choose an aerosol look-up table, and compute O − B |
| [3DVar and 3DEnVar](da/variational.md) | run variational DA with a static or an ensemble background-error covariance and check the result |

## Before you start

* A Derecho account and a project code to charge jobs to.
* Basic Linux shell skills (`cd`, `ls`, editing a file) and a little Python.
* Room in `/glade/derecho/scratch/$USER` for runs (plus roughly 30 GB in `/glade/work/$USER` if you build your own mpas-bundle).

## Choosing the case

All run commands read their settings from **`setups/case_settings.sh`**. There are two cases: a **60 km** global
mesh (`60km`) and a **low-resolution 120 km** mesh (`lowres`) that runs in a few minutes on one node. Pick one with

```bash
export TUTORIAL_CASE=lowres      # or 60km
source setups/case_settings.sh
```

and nothing else in the instructions changes. The low-resolution case is the default and the one to use in a classroom.

## Repository layout

```text
setups/case_settings.sh     case settings (paths, mesh, PBS resources): the one file to edit to switch cases
setups/existing_build.md    how to use the existing mpas-bundle build and set up your environment
setups/derecho.md           how to build your own mpas-bundle on Derecho
obs/                        IODA page (notebook), sample raw inputs (obs/inputs) and converted files (obs/ioda)
ufo/hofx_aod.md             UFO, H(x) and the CRTM aerosol look-up tables
da/variational.md           3DVar and 3DEnVar
yamls/                      JEDI YAML templates and render_yaml.sh, which fills in the case settings
jobs/run_jedi.pbs           generic PBS job script for the JEDI executables
_snippets/                  text shared by several pages
```
