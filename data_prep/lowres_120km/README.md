# How the 120 km tutorial case was made

This folder records how the low-resolution (`lowres`) sample data for the tutorial were prepared, so the
case can be checked, rebuilt for another date, or extended. It is for maintainers and is not part of the
published site (`data_prep/**` is excluded in `myst.yml`).

| | |
|---|---|
| Case | MPAS quasi-uniform **120 km** mesh `x1.40962`, 55 levels, model top 30 km |
| Analysis time | **2024-07-22 18 UTC**, 6-hour window 15–21 UTC |
| Source experiment | syha **r6_oci** (60 km cycling DA with PACE OCI AOD) |
| Why this cycle | strong Canadian wildfire smoke: RMS O−B of OCI 550 nm AOD 0.33, 814 obs with O−B > 1 over western Canada and the northern US |
| JEDI build | `/glade/work/swei/projects/mmm.pace_aod/repos/update-mpas-bundle` (GNU 12.4.0, spack-stack 1.9.3) |
| Work area (scratch) | `/glade/derecho/scratch/swei/tutorial_lowres/` |
| Prepared | 2026-12-18 to 2026-12-22 |
| Existing build users can run with | see "Shortcut: use an existing build" in `setups/derecho.md` |

`scripts/` and `configs/` hold copies of every script and configuration used. The paths inside them are the
ones used for the real run.

## 1. Overview

Everything comes from the 60 km r6_oci run. Nothing is re-run with the forecast model. The 60 km fields are
remapped to the 120 km mesh with first-order conservative weights.

```
r6_oci 60 km                         remap (ESMF conservative)          120 km tutorial case
-----------------------------------  --------------------------------   ------------------------------
CyclingDA/2024072218/bg/bg.*.nc  ->  remap_mpas_state.py             -> bg/mpasout.2024-07-22_18.00.00.nc
commonB/r6_60_cyc/2024072212/memNNN  remap_ens.pbs (60 members)      -> ens/memNNN/mpasout.*.nc
invariant.163842.nc (GOCART2G part)  add_gocart2g_invariant.py       -> x1.40962.invariant.nc
r6 stddev (r5 + sea salt ocean only) remap_mpas_state.py + land mask -> bump/static/mpas.stddev.nc
r5/r6 aerosol length scales          explicit NICAS (build_static_b) -> bump/static/mpas_nicas_*
r6 localization 600 km / 30 km       explicit NICAS (build_loc)      -> bump/loc/bumploc_600km30km_*
nmmm0081 obs store, 2024072218       symlinks                        -> obs/*.h5
```

## 2. Inputs

| What | Path |
|---|---|
| r6 background (60 km) | `/glade/derecho/scratch/syha/pandac/syha_r6_oci/CyclingDA/2024072218/bg/bg.2024-07-22_18.00.00.nc` |
| r6 ensemble, 60 members (6-h forecasts from 2024072212) | `/glade/derecho/scratch/syha/pace_cycling_2024/commonB/r6_60_cyc/2024072212/memNNN/mpasout.2024-07-22_18.00.00.nc` |
| r6 60 km invariant (has the GOCART2G static fields) | `/glade/derecho/scratch/syha/pandac/syha_r6_oci/CyclingDA/2024072218/invariant.163842.nc` |
| r6 standard deviations (what r6 reads) | `/glade/work/syha/PACE/r6_inputs/seasalt_landmask_20261203/mpas.stddev.seasalt_ocean_only.nc` |
| r5 B parameters (r6 uses the r5 NICAS) | `/glade/campaign/ncar/nmmm0081/input/jedi/bump/60km_aug2024_r5/hdiag_var/merge/mpas.{stddev,cor_rh,cor_rv}.nc` |
| 120 km mesh files | `/glade/campaign/ncar/nmmm0081/Data/MPASJEDI_TUTORIAL_202509_NCAR/MPAS_namelist_stream_physics_files/` (`x1.40962.invariant.nc`, `streams.atmosphere_120km`) |
| 120 km graph partitions | `/glade/campaign/ncar/nmmm0081/Data/MPAS-Workflow/pandac/MPAS_GRAPH/x1.40962.graph.info.part.128` |
| Unit-sphere grid files for `mpas2esmf` | 60 km `/glade/campaign/ncar/nmmm0081/Data/MPAS-Workflow/pandac/MPAS_GRAPH/x1.163842.grid.nc`, 120 km `/glade/work/swei/tmp/testdata/jw_baroclinic_wave/x1.40962.grid.nc` (both checked against the invariant files: cell positions agree to 1e-7 rad) |
| Observations | `/glade/campaign/ncar/nmmm0081/input/obs/{oci_uaa_pace_aod,aeronet_l20_aod}/2024072218/*.h5` |
| CRTM coefficients | `/glade/campaign/ncar/nmmm0081/input/jedi/crtm_coeffs/` |

What r6_oci itself uses for B (from its `jedi.log`): NICAS and vertical balance from
`60km_aug2024_r5/{nicas,v_bal}`, standard deviations from the `seasalt_ocean_only` file above, localization
`60km/localization/loc_600km30km`. The r6 standard deviations are the r5 ones with `qseas1`–`qseas5` set to
zero on land (28.4 % of cells); the other 38 variables are bit-identical.

## 3. Remapping weights (MPAS-Tools)

Tool: `mesh_tools/mpas2esmf` from MPAS-Tools (`/glade/work/swei/projects/mmm.pace_aod/repos/mpas-tools`,
commit `a722955e`). `nc-config` on Derecho does not report a Fortran compiler, so it was built with:

```bash
module load gcc netcdf
cd mesh_tools/mpas2esmf
make FC=gfortran FCINCLUDES="$(nf-config --fflags)" FCLIBS="$(nf-config --flibs)"
```

`mpas2esmf` needs grid files with `sphere_radius = 1` (the `x1.*.grid.nc` files, not the invariant files).
It writes `mpas_esmf.nc` and `mpas_scrip.nc` in the current folder:

```bash
cd regrid/esmf_60km  && mpas2esmf x1.163842.grid.nc x1.163842 2026-12-21
cd regrid/esmf_120km && mpas2esmf x1.40962.grid.nc  x1.40962  2026-12-21
ESMF_RegridWeightGen -s esmf_60km/mpas_esmf.nc -d esmf_120km/mpas_esmf.nc \
    -w map_60km_to_120km_conserve.nc -m conserve --src_loc center --dst_loc center \
    --ignore_unmapped --no_log
```

Result: 368,643 weights, every 120 km cell covered, row sums 1 within 1e-8. First-order conservative
weights were chosen because coarsening is an area average, and they keep aerosol mass.

Why not `mpasjedi_convertstate.x`: MPAS-JEDI interpolates through atlas fields on cell centres
(`State::changeResolution`), and `to_fieldset` copies entries `1:nCells` of every field, so the edge wind `u`
would be silently wrong. It also needs a full 120 km template file and a GOCART2G invariant (see 5).

## 4. Background and ensemble (`scripts/remap_mpas_state.py`)

```bash
python remap_mpas_state.py map_60km_to_120km_conserve.nc <60 km mpasout> <120 km invariant> <out.nc>
```

What it does to each field:

| Field type | Treatment |
|---|---|
| every real `(.., nCells, ..)` field | sparse weights (conservative) |
| flags `xland` (1/2), `seaice`, `xice`, `snowc` (0/1) | remapped, then rounded back |
| `ter` | taken from the 120 km mesh |
| edge wind `u` | rebuilt at 120 km edges from the remapped `uReconstructZonal/Meridional` (mean of the two cells sharing the edge, projected on the edge normal `angleEdge`) |
| scalars, `xtime` | copied |

Output is CDF5, with the same variables as the r6 file (509 MB). Run time is ~11 min per member, almost all of
it reading the 2 GB source file. The 60 members ran 15 at a time on one Derecho node (`scripts/remap_ens.pbs`,
47 min).

Checks (`scripts/check_remap.py`):

| Check | Result |
|---|---|
| area-weighted global means (theta, qv, rho, ps, all aerosols, PM2.5) | equal to the 60 km values within 1e-9 |
| smoke plume, western Canada, `qocphilic` lowest 15 levels | mean 2.63e-8 vs 2.64e-8 kg/kg; peak 1.5e-7 vs 2.1e-7 (smoothing) |
| rebuilt `u` vs 60 km `u` at matching edges | correlation 0.999, RMS difference 0.68 m/s (RMS wind 12.8 m/s) |
| ensemble mean (20 members, level 11) | unchanged |
| ensemble spread | 10–25 % smaller than at 60 km (coarsening removes small-scale differences) |

## 5. Mesh files for the 120 km run directory

| File | How it was made |
|---|---|
| `namelist.atmosphere_120km` | r6's 60 km namelist with three changes: `config_dt` 360 → 720, `config_len_disp` 60000 → 120000, `config_block_decomp_file_prefix` → `x1.40962.graph.info.part.` |
| `streams.atmosphere_120km` | the 2025 tutorial 120 km streams file (expects `x1.40962.invariant.nc` and `templateFields.40962.nc` in the run folder) |
| `x1.40962.invariant.nc` | the 2025 tutorial 120 km invariant **plus 10 GOCART2G static fields** (`erod`, `clayfrac`, `sandfrac`, and `dms/h2o2/oh/no3/pres/dpres/ptrop_gocart2G_clim`) remapped from r6's 60 km invariant (`scripts/add_gocart2g_invariant.py`). Means match the 60 km file. |
| `templateFields.40962.nc` | same 108 variables as r6's 60 km template (`scripts/make_template_120km.py`): copied from the 120 km init file `x1.40962.init.2018-04-29_06.00.00.nc` where it has them, zero otherwise; `pressure_base` filled by nearest neighbour from the 60 km background (`scripts/fill_pressure_base.py`); `xtime` set to 2024-07-22_18:00:00 |
| physics tables, `stream_list.atmosphere.*`, `geovars.yaml`, `keptvars.yaml`, `obsop_name_map.yaml` | links to r6's files |
| `x1.40962.graph.info.part.128` | from `MPAS_GRAPH` |

Why the invariant needs the extra fields: this MPAS build has GOCART2G (`DO_GOCART2G`), and the `invariant`
stream in `MPAS/src/core_atmosphere/Registry.xml` then also reads those 10 fields. Without them, geometry setup
stops with `dimension 'nDustErosionDim' is not defined in the file x1.40962.invariant.nc`.

## 6. Static B (`scripts/build_static_b.pbs`, `configs/run_nicas_static_b.yaml`)

B = Σ C Σ for the 20 GOCART2G aerosol species. There is no correlation between species.

**Σ (standard deviations).** r5's `mpas.stddev.nc` was remapped to 120 km with the same weights. Then
`qseas1`–`qseas5` were set to zero on 120 km land cells (`landmask == 1`, 28.0 %). This reproduces r6's
`seasalt_ocean_only` file on the 120 km mesh. Masking after the remap keeps the coastline sharp, which
remapping r6's file would not. The r5-only version is kept as `mpas.stddev.r5_remapped.nc`.

**C (correlations).** One NICAS operator shared by all species (`multivariate strategy: duplicated`) with
explicit length scales:

| | Value | Where it comes from |
|---|---|---|
| horizontal support radius | 1640 km | r5/r6 aerosol `cor_rh` median 1.16e6 m × 1.41 |
| vertical support radius | 2.4 km (`bump vunit: avgheight`) | r5/r6 aerosol `cor_rv` median 1.7e3 m × 1.41 |
| NICAS resolution | 8 | as r5 |

With `explicit length-scales: true`, BUMP takes the value as the **support radius**, where the correlation
reaches zero. When it reads `cor_rh`/`cor_rv` from files, it multiplies by about 1.41 instead (r5's 1160 km gave
a 1640 km support radius). The values above therefore match r6's correlation width. r5's length scales vary
little between species (horizontal 1.0–1.35e6 m, vertical 1.2–2.7e3 m), so one shared operator is a small
simplification.

Output: local NICAS files for **128 MPI tasks** (`mpas_nicas_local_000128-*.nc`, `mpas_nicas_grids_local_000128-*.nc`),
the global file, `mpas.nicas_norm.nc`, and a Dirac test (`mpas.dirac_nicas.nc`) for `qocphilic` and `qdust1` at
4 points (western Canada, Sahara, East Asia, South Atlantic) on level 36. The DA runs must use 128 tasks.

History of this step:

1. First try: `univariate` (one NICAS per species) with the remapped r5 `cor_rh`/`cor_rv` files. It ran out of
   memory (242 GB on a 235 GB node) after 12 of the 20 species. r5 built each species as a separate 4-node job.
2. eckit's YAML parser reads `date: *date,` inside an inline `{...}` mapping as an anchor named `date,`.
   Use block style for these entries.
3. `duplicated` with 1200 km / 1.7 km: 1.5 min, 129 GB. The Dirac test showed a correlation of 0.55 at
   400 km, zero at 1200 km, and zero at ±1.6 km vertically: narrower than r6.
4. Final: `duplicated` with 1640 km / 2.4 km (the values above): 1.3 min, 110 GB, 5.9 GB of files.
   The 1200 km / 1.7 km files are kept in `bump_static/nicas_1200km1.7km/`.

Final Dirac test (`qocphilic`, western Canada point, 56.7°N 119.4°W, about 4.3 km height): the peak is 1.00
and the normalization factors are 1.03–1.08.

| Horizontal distance | 0 | 200 km | 400 km | 600 km | 800 km | 1000 km | 1200 km | 1600 km |
|---|---|---|---|---|---|---|---|---|
| Correlation | 1.00 | 0.91 | 0.72 | 0.50 | 0.28 | 0.13 | 0.04 | 0.00 |

Vertically the correlation is 0.5 at about ±0.9 km and zero at about ±2 km.

The tutorial 3DVar template reads the strategy from the case settings (`@B_STRATEGY@`): `univariate` for the
60 km case (r5 B) and `duplicated` for this case.

## 7. Localization for 3DEnVar (`scripts/build_loc.pbs`, `configs/run_bumploc_600km30km.yaml`)

The localization is the same as r6's (`bumploc_600km30km`), rebuilt on the 120 km mesh. The recipe is the 60 km
one, `/glade/campaign/ncar/nmmm0081/input/jedi/bump/60km/localization/loc_600km30km/bumploc.yaml`: explicit
support radii of **600 km** horizontally and **30 km** vertically (`bump vunit: height`), one operator for all
variables (`multivariate strategy: duplicated`), resolution 8. The calibration variables are the 20 aerosols.
Files prefix `bumploc_600km30km`, local files for **128 tasks**. The job took 1.4 min, used 87 GB, and wrote
1.9 GB. BUMP uses all 40,962 cells (`nc1`), since a 600 km support at resolution 8 needs the full 120 km grid.

Dirac test (`qocphilic`, western Canada point, peak 0.98 at about 3.6 km height):

| Horizontal distance | 0 | 100 km | 200 km | 300 km | 400 km | 500 km | 600 km |
|---|---|---|---|---|---|---|---|
| Localization | 0.98 | 0.77 | 0.44 | 0.22 | 0.05 | 0.01 | 0.00 |

| Height above the point | +3 km | +6 km | +13 km | +26 km |
|---|---|---|---|---|
| Localization | 0.88 | 0.81 | 0.36 | 0.02 |

The first two attempts crashed with a segfault on one rank right after geometry setup. The cause was the
`background` block: the toolbox reads the background through the model-to-analysis variable change unless the
YAML says `stream name: control` and `transform model to analysis: false`, and with only aerosol variables
listed that crashes. Both lines are now in the config (they were already in the static B config). `bump vunit`
was not the cause.

## 8. Observations

The obs files for this cycle are links to the nmmm0081 store:
`oci_uaa_pace_aod_obs_2024072218.h5` (289,265 locations, 9 channels) and `aeronet_l20_aod_obs_2024072218.h5`
(5,440 locations, 8 channels).

## 9. Test: HofX3D at 120 km

Run folder `hofx_test/`, rendered from `yamls/hofx3d_aod.yaml` with the tutorial's `jobs/run_jedi.pbs`, 1 node,
128 tasks, baseline `AerosolCoeff.nc4`, filters PreQC + bounds check only. It finished in about 1 min with
`status = 0`.

| | QC-passed obs | mean O | mean H(x) | O − B | RMS | r |
|---|---|---|---|---|---|---|
| OCI 550 nm | 253,064 | 0.307 | 0.218 | +0.089 | 0.42 | 0.76 |
| OCI 870 nm | 119,928 | 0.147 | 0.127 | +0.020 | 0.08 | 0.83 |
| AERONET 500 nm | 5,270 | 0.315 | 0.219 | +0.096 | 0.25 | 0.87 |
| r6 60 km, OCI 550 nm (GOCART-GEOS5 LUT, thinned, background check) | 47,039 | 0.287 | 0.228 | +0.059 | 0.33 | 0.80 |

Problems found on the way, all fixed:

| Error | Cause | Fix |
|---|---|---|
| `nDustErosionDim ... not defined in x1.40962.invariant.nc` | GOCART2G static fields missing | 120 km GOCART2G invariant (section 5) |
| `oznini: failure opening OZONE_PLEV.TBL` | physics tables not linked | link the tables |
| `CRTM_Init(FAILURE) : Error loading SpcCoeff data` (`v.oci_uaa.SpcCoeff.bin not found`) | UFO defaults to `Binary` coefficient files | `SpcCoeff_Format: netCDF` and `TauCoeff_Format: netCDF` added to the tutorial templates |
| `Could not open block decomposition file for 128 blocks` (convertstate test) | broken link to `120kmMeshGFS/...part.128` | use `MPAS_GRAPH` |

## 10. Known limitations

- **Smoothing.** Plume peaks drop (OC peak −30 %), and ensemble spread is 10–25 % smaller than at 60 km.
- **Terrain.** The remap is horizontal along model levels. The 120 km terrain is smoother than the 60 km
  terrain, so near steep mountains `surface_pressure` and the lowest levels do not exactly match the 120 km
  `ter`. This is acceptable for H(x) and aerosol DA; it should not be used to start a forecast.
- **Template.** Fields that are zero in `templateFields.40962.nc` (hydrometeors other than qv, radiation
  diagnostics) are not used by the tutorial applications.
- **Static B** is a simplified version of r6's: one correlation operator for all species, met variables and
  vertical balance not included (the tutorial analyses aerosols only).
- **Source data on scratch.** The r6 files are on syha's scratch, and the prepared files are on swei's scratch,
  until they are staged (section 11, done 2026-12-22). Scratch is purged.
- **Publishing.** The fields are derived from syha's r6_oci; check with syha before putting extracts on a public site.

## 11. Staged data

On 2026-12-22, everything was copied (real files, no links, readable by all users) to
**`/glade/work/swei/mpas-gocart2g-jedi/tutorial`**, the default `TUTORIAL_DATA` in `setups/case_settings.sh`.
The copy was made with `scripts/stage_120km.sh`; its log is `/glade/work/swei/mpas-gocart2g-jedi/stage_120km.log`.

```text
/glade/work/swei/mpas-gocart2g-jedi/tutorial/          42 GB
├── crtm_coeffs/              2.2 GB   whole nmmm0081 crtm_coeffs folder (all aerosol LUTs, sensor files)
├── obs/                       12 MB   oci_uaa_pace_aod_obs_2024072218.h5, aeronet_l20_aod_obs_2024072218.h5
└── 120km/                     40 GB
    ├── run_inputs/   31 files: namelist/streams_120km, x1.40962.invariant.nc (GOCART2G),
    │                 templateFields.40962.nc, x1.40962.graph.info.part.128, stream_list.atmosphere.*,
    │                 geovars/keptvars/obsop_name_map.yaml, MPAS physics tables
    ├── bg/           mpasout.2024-07-22_18.00.00.nc
    ├── ens/          mem001 ... mem060/mpasout.2024-07-22_18.00.00.nc
    ├── bump/static/  mpas_nicas_*_000128-*, mpas_nicas.nc (global), mpas.nicas_norm.nc, mpas.dirac_nicas.nc,
    │                 mpas.stddev.nc
    └── bump/loc/     bumploc_600km30km_nicas_*_000128-*, global file, nicas_norm, dirac_nicas
```

The `lowres` block of `setups/case_settings.sh` points at this copy: `MESH_NAME=x1.40962`, `MESH_RES=120km`,
analysis 2024-07-22T18:00:00Z (window from 15 UTC, `PT6H`), `NMEMBERS=60`, `LOC_PREFIX=bumploc_600km30km`,
`B_STRATEGY=duplicated`, `NPROC=128`, `PBS_SELECT=select=1:ncpus=128:mpiprocs=128:mem=235GB`,
`PBS_WALLTIME=00:15:00`. The analysis time is now set per case.

The global NICAS files are only needed to make local files for a task count other than 128.

## 12. Test of the tutorial itself from the staged copy (2026-12-22)

The three tutorial applications were run exactly as the H(x) and DA pages tell students to:
`TUTORIAL_CASE=lowres`, `source setups/case_settings.sh`, `ln -sf $CASE_DATA/run_inputs/* .`, the rendered
templates, and `jobs/run_jedi.pbs` with `$PBS_SELECT` (1 node, 128 tasks). The build was
`/glade/work/swei/mpas-gocart2g-jedi/mpas-bundle`, PACE-DAAQ/mpas-bundle `mpas-gocart2g` at `d52f5ee`. The run
folders are in `/glade/derecho/scratch/swei/mpas-gocart2g-jedi-tutorial/lowres_test/{hofx,3dvar,3denvar}`. All three
finished with `status = 0` on the first try.

| | Wall time | Iterations | J start → end | Final Jo/n (OCI) | Jb |
|---|---|---|---|---|---|
| HofX3D | 1.0 min | – | – | – | – |
| 3DVar (static B) | 2.3 min | 60 (limit reached) | 39,512 → 17,635 | 0.47 | 281 |
| 3DEnVar (60 members) | 5.0 min | 32 (norm reduction 1e-3 reached) | 39,512 → 17,016 | 0.29 | 613 |

47,839 OCI 550 nm observations were assimilated (after PreQC, bounds check, 30 km thinning and background
check). AERONET is monitoring only (all 8 channels, 42,111 values; `Jo/n = 61` because its error is 0.02, and it
does not enter J).

| Fit (mean / RMS) | O − B | O − A, 3DVar | O − A, 3DEnVar |
|---|---|---|---|
| OCI 550 nm (assimilated) | +0.097 / 0.374 | +0.035 / 0.298 | +0.049 / 0.252 |
| AERONET 500 nm (not assimilated, 5,270 obs) | +0.096 / 0.249 | +0.014 / 0.194 | +0.009 / 0.252 |

Both analyses remove most of the low bias. 3DVar also lowers the AERONET RMS; 3DEnVar fits OCI more closely
but leaves the AERONET RMS unchanged, which is a useful discussion point for the exercises. The increments are
aerosol-only (theta unchanged), and no analysis value is negative. Largest increments: `qocphilic` +2.2e-7
(3DVar) / +2.9e-7 (3DEnVar) kg/kg, in the smoke region.

## 13. Still to do

- Make the H(x)/DA page figures and the visualization exercises.
- Stage the 60 km case (`$TUTORIAL_DATA/60km/`) if it is still wanted; nothing for it is staged yet.
- The working area `/glade/derecho/scratch/swei/tutorial_lowres/` can be deleted once the staged copy is tested
  (all scripts and configs are in this folder).
