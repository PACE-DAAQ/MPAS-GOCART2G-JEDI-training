---
title: Running JEDI on Derecho
short_title: Running JEDI on Derecho
---

All the examples in this tutorial run executables from **[PACE-DAAQ/mpas-bundle](https://github.com/PACE-DAAQ/mpas-bundle)**.
A *bundle* is one repository that pulls in all the pieces JEDI needs and builds them together:

| Component | What it does |
|---|---|
| **oops** | The "engine" of JEDI: runs H(x), 3DVar, 3DEnVar, … |
| **ioda** | Reads and writes observation files (IODA format) |
| **ufo** | Observation operators (H) and quality-control filters |
| **crtm** | Community Radiative Transfer Model, used to compute AOD from aerosol mass |
| **saber** | Background-error covariance models (BUMP/NICAS, ensemble, localization) |
| **vader** | Variable changes (e.g. derive one model variable from others) |
| **MPAS** (`gocartMPAS`) | The MPAS-Atmosphere model coupled with GOCART2G aerosols |
| **mpas-jedi** | The "interface" that lets JEDI talk to MPAS |
| **iodaconv** | IODA converters: Python scripts that turn raw observation files into IODA files |

The `mpas-gocart2g` branch (the default branch) pins every component to a tested commit, except
`gocartMPAS` (`main`) and `ioda-converters` (`develop`), which follow their latest versions.

## Pick one

| | When to choose it | Time |
|---|---|---|
| **[Use the existing build](existing_build.md)** | You only want to run the tutorial. **Recommended for the class.** | a few minutes |
| **[Build your own](derecho.md)** | You want to change JEDI or MPAS code, or need a build that won't change under you. | about 1 hour, mostly waiting |

Either way, finish with the environment set-up at the end of the page you chose. Every later page assumes it.
