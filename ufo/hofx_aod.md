---
title: UFO and H(x) for aerosol optical depth
short_title: UFO and H(x)
---

```{include} ../_snippets/case_settings.md
```

## 1. What is H(x)?

A model and an instrument "speak different languages". MPAS-GOCART2G predicts the **mass** of 20 aerosol species in
every grid box (for example, kilograms of dust per kilogram of air), while a satellite measures **AOD**: how much
sunlight the whole column of aerosol removes at a given wavelength. To compare them we need a translator.

That translator is the **observation operator H**. Applied to the model state **x**, it gives **H(x)**, the
observation the instrument *would have measured* if the model were perfect. H(x) is also called the
*model-simulated observation*, or in JEDI language the **`hofx`**.

The difference between what was observed and what the model predicts,

$$
d = y - H(x_b),
$$

is called the **innovation** or **O − B** (observation minus background). Computing H(x) and looking at O − B is the
first step of every data-assimilation study: it tells you how good your model is and whether the observations
and the operator make sense, *before* you try to assimilate anything.

## 2. How UFO computes H(x)

**UFO** (Unified Forward Operator) is the JEDI component that contains the observation operators and the quality-control
filters. Computing H(x) for one observation type takes four steps:

```text
 model state x  ──►  ① GeoVaLs  ──►  ② obs operator  ──►  H(x)  ──►  ③ filters  ──►  ④ output (IODA file)
 (MPAS mesh)        (model columns     (AodCRTM: column       (one value per         (keep / reject          (ObsValue, hofx,
                     at obs locations)  aerosol → AOD)         location & channel)    observations)            EffectiveQC, …)
```

1. **GeoVaLs** (Geophysical Values at Locations). mpas-jedi takes the model column nearest to each observation (by
   interpolation) and hands UFO the variables the operator asks for: temperature, pressure, humidity and the aerosol
   mass mixing ratios.
2. **Observation operator.** For AOD we use **`AodCRTM`**, which calls the **CRTM** radiative-transfer library.
3. **Filters.** Quality-control rules decide which observations to keep (e.g. reject negative AOD, or keep only good
   quality flags).
4. **Output.** UFO writes an IODA file containing the original observations plus `hofx` and the QC result.

## 3. From aerosol mass to AOD: the CRTM look-up tables

For each model layer *k* and aerosol species *s*, CRTM computes the layer optical depth as

$$
\tau_{s,k}(\lambda) = \beta_{s}(\lambda, r_\text{eff}, \text{RH}) \times M_{s,k},
$$

where $M_{s,k}$ is the aerosol mass in the layer (kg m⁻²) and $\beta_s$ is the **mass extinction coefficient**
(m² kg⁻¹): how much light one kilogram of that aerosol removes. AOD is the sum over all layers and all species:

$$
\text{AOD}(\lambda) = \sum_{s}\sum_{k} \tau_{s,k}(\lambda).
$$

$\beta_s$ depends on the aerosol type, its particle size $r_\text{eff}$, the wavelength $\lambda$ and, for particles
that absorb water (sulfate, sea salt, hydrophilic carbon), the **relative humidity**: wet particles swell and scatter
more light. Computing $\beta_s$ from first principles (Mie theory) is expensive, so CRTM reads it from a pre-computed
**aerosol look-up table (LUT)**, the file `AerosolCoeff.*`.

### Available aerosol LUTs

These files ship with CRTM v3 (`CoefficientPath` in the YAML points to the folder that contains them):

| `AerosolCoeff_File` | Aerosol model (set by the file name) | Aerosol types in the table | Wavelengths | How humidity is handled |
|---|---|---|---|---|
| **`AerosolCoeff.nc4`** (baseline) | `CRTM` | 8: dust, sea salt (4 size modes: SSAM, SSCM1–3), organic carbon, black carbon, sulfate | 0.2–37 µm (61) | UFO computes a humidity-dependent effective radius; CRTM interpolates the table over 36 radii |
| `AerosolCoeff.GOCART-GEOS5.nc4` | `GOCART-GEOS5` | 21: dust 1–5, sea salt 1–5, OC 1–2, BC 1–2, sulfate 1–2, nitrate 1–3, brown carbon 1–2 | 0.25–40 µm (61) | Table has 36 RH values; CRTM interpolates in RH |
| `AerosolCoeff.CMAQ.nc4` | `CMAQ` | 8: dust, soot, water soluble, sulfate, sea salt, water, insoluble, dust-like | 0.2–37 µm (61) | Log-normal size distributions per type; UFO computes a humidity-dependent effective radius for hydrophilic species |
| `AerosolCoeff.NAAPS.nc4` | `NAAPS` | 4: dust, smoke, sea salt, anthropogenic + biogenic fine particles | **0.45**–12.5 µm (19) | Table has 21 RH values |

Each LUT also comes in a binary version (`.bin`); set `AerosolCoeff_Format: Binary` to use it.

**We use `AerosolCoeff.nc4`, the CRTM default table, as the baseline.**

:::{warning} The file name matters
UFO works out the aerosol model **from the exact file name**. Only the eight names in the table above (`.nc4` or
`.bin`) are recognized; a renamed or extra file (e.g. `AerosolCoeff.GOCART-GEOS5.18.nc4`) stops the run with
`cannot infer the aerosol model from AerosolCoeff_File`.

For the `GOCART-GEOS5` and `NAAPS` tables, **also set `Aerosol_Model: GOCART-GEOS5`** (or `NAAPS`) in
`obs options`. UFO passes relative humidity to CRTM only when this key is set. Without it there is no error message,
but the humidity growth of the particles is silently ignored.
:::

:::{note} NAAPS and short wavelengths
The NAAPS table starts at 450 nm. Channels below that (OCI 354/388 nm, AERONET 340/380/440 nm, …) are outside the
table and shouldn't be simulated with it.
:::

### `AerosolOption`: which model species go into CRTM

The model and the LUT each have their own list of aerosol species. **`AerosolOption`** tells UFO which model
species to read (as GeoVaLs) and pass to CRTM:

| `AerosolOption` | Species (count) | Intended model |
|---|---|---|
| `aerosols_gocart_default` | sulfate; BC ×2; OC ×2; dust ×5; sea salt ×4 (14) | GOCART (GSI-era) |
| `aerosols_gocart_gefs` | as above + sea salt 5 (15) | GEFS-Aerosols |
| `aerosols_gocart_ufs` | as above + nitrate ×3 (18) | UFS-Aerosols |
| `aerosols_gocart_geos` | same 18 as UFS | GEOS |
| **`aerosols_gocart2g_mpas`** | as above + **brown carbon ×2** (20) | **MPAS-GOCART2G (this tutorial)** |

The full species names are the 20 `mass_fraction_of_..._in_air` variables listed in the YAML below.

:::{important} The species must match both the model and the LUT
1. **Model side.** Every species in `AerosolOption` must exist in the model state; otherwise H(x) stops with an
   error because the variable cannot be found. MPAS-GOCART2G carries all 20, so we use `aerosols_gocart2g_mpas`.
2. **LUT side.** Every species must be **mapped to an aerosol type in the LUT**. What UFO does with a species that
   the table doesn't have depends on the table:

| Model species | `AerosolCoeff.nc4` (CRTM) | `GOCART-GEOS5` | `CMAQ` | `NAAPS` |
|---|---|---|---|---|
| dust 1–5 | dust (radius per bin) | DU1–DU5 | dust | dust |
| sea salt 1–5 | SSAM, SSCM1, SSCM2, SSCM3, SSCM3 | SS1–SS5 | sea salt | sea salt |
| OC hydrophobic / hydrophilic | organic carbon | OC1 / OC2 | insoluble / water soluble | smoke |
| BC hydrophobic / hydrophilic | black carbon | BC1 / BC2 | insoluble / soot | smoke |
| sulfate | sulfate | SU1 | sulfate | fine particles |
| nitrate 1–3 | **ignored** ⚠️ | NI1–NI3 | water soluble | fine particles |
| brown carbon phobic / philic | **ignored** ⚠️ | BRC1 / BRC2 | insoluble / water soluble | smoke |

With the baseline `AerosolCoeff.nc4` and `aerosols_gocart2g_mpas`, **nitrate and brown carbon are not in the table**:
UFO prints a warning such as

```text
mass_fraction_of_nitrate001_in_air is not included in CRTM LUT; ignored
```

and those species add **nothing** to the simulated AOD, so H(x) can be biased low where nitrate or brown carbon
matter (polluted regions, biomass-burning smoke). With `CMAQ` or `NAAPS`, an unmapped species is an **error**.
Always read the warnings at the top of the log, and choose the LUT whose species list matches your model.
:::

## 4. The `AodCRTM` block in a YAML file

JEDI programs are controlled by YAML files. This is how the AOD operator is set up in this tutorial:

```yaml
obs operator:
  name: AodCRTM
  Absorbers: [H2O, O3]                       # gases CRTM needs for the atmosphere profile
  obs options:
    Sensor_ID: v.oci_uaa                      # CRTM coefficient file v.oci_uaa.SpcCoeff.nc (wavelengths of the sensor)
    CoefficientPath: /path/to/crtm_coeffs/    # folder with the SpcCoeff, TauCoeff and AerosolCoeff files
    EndianType: little_endian
    AerosolCoeff_File: AerosolCoeff.nc4       # the aerosol LUT (see the table above)
    AerosolCoeff_Format: netCDF
    SpcCoeff_Format: netCDF                   # the sensor files are netCDF (.nc); the default is Binary (.bin)
    TauCoeff_Format: netCDF
    AerosolOption: aerosols_gocart2g_mpas     # the model species to use
    model units coeff: 1e9                    # unit conversion, see below
```

| Option | Meaning |
|---|---|
| `Sensor_ID` | The instrument. Its CRTM file (`<Sensor_ID>.SpcCoeff.nc`) lists the wavelengths of the channels. It must match the observation file (see the converter table in [](../obs/ioda_format_converters.ipynb)). |
| `AerosolCoeff_File` | The aerosol LUT. The name also sets the aerosol model. |
| `SpcCoeff_Format`, `TauCoeff_Format` | File format of the sensor coefficient files. The default is `Binary`, which makes CRTM look for `<Sensor_ID>.SpcCoeff.bin`; our files are netCDF, so set both to `netCDF`. Forgetting this gives `CRTM_Init(FAILURE) : Error loading SpcCoeff data`. |
| `Aerosol_Model` | Only needed for `GOCART-GEOS5` and `NAAPS`, to switch on the RH dependence. |
| `AerosolOption` | Which model species are read and passed to CRTM. |
| `model units coeff` | Factor that converts the model's aerosol units to what UFO expects (µg kg⁻¹). MPAS-GOCART2G stores kg kg⁻¹, so the factor is 10⁹. **If this is wrong, AOD will be off by orders of magnitude.** |

## 5. A complete H(x) configuration

The file `yamls/hofx3d_aod.yaml` in this repository computes H(x) for PACE OCI and AERONET AOD. Its main sections are:

| Section | What it says |
|---|---|
| `time window` | Use observations from a 6-hour window centred on the analysis time (15–21 UTC for the 120 km case, 21–03 UTC for the 60 km case). |
| `geometry` | The MPAS mesh, through the MPAS namelist and streams files. |
| `state` | The model state x: the background file and the variables to read (meteorology, surface, 20 aerosol species). |
| `observations` → `observers` | One entry per observation type: the input/output files, the channels, the operator and the filters. |

One observer looks like this:

```yaml
- obs space:
    name: oci_uaa_aod
    obsdatain:
      engine: {type: H5File, obsfile: <obs folder>/oci_uaa_pace_aod_obs_<YYYYMMDDHH>.h5}
    obsdataout:
      engine: {type: H5File, obsfile: ./hofx/hofx_oci_uaa_aod_<YYYYMMDDHH>.h5}
    simulated variables: [aerosolOpticalDepth]
    channels: 1-9                         # all 9 OCI wavelengths
  obs operator:
    <<: *aodCRTM                          # reuse the AodCRTM block defined at the top of the file
    obs options:
      <<: *aodCRTMOptions
      Sensor_ID: v.oci_uaa
  obs filters:
  - filter: PreQC                         # keep observations whose quality flag is <= 1
    maxvalue: 1
  - filter: Bounds Check                  # reject AOD outside [0, 4.9]
    filter variables: [{name: aerosolOpticalDepth, channels: 1-9}]
    minvalue: 0.0
    maxvalue: 4.9
```

:::{tip} YAML anchors
`&name` gives a block a name (an *anchor*), and `*name` or `<<: *name` reuses it. Keys that start with `_`
(like `_aod crtm operator`) are ignored by JEDI, so they are a handy place to define anchors once and reuse them for
every observer.
:::

:::{note} Quality flags
The meaning of `PreQC` values depends on the product: for some, 0 is the best quality; for others, a larger number is
better. Always check the product documentation before choosing `minvalue`/`maxvalue`.
:::

## 6. Run H(x) on Derecho

Set up your environment ([Step 6 of the build page](../setups/derecho.md#step-6-set-up-your-environment-for-the-rest-of-the-tutorial)),
then:

```bash
TUTORIAL=<your copy of the tutorial repository>
source $TUTORIAL/setups/case_settings.sh

# 1. A clean run directory with the MPAS/JEDI input files linked in
mkdir -p $WORK_DIR/hofx && cd $WORK_DIR/hofx
ln -sf $CASE_DATA/run_inputs/* .
mkdir -p hofx

# 2. Write the YAML for this case
bash $TUTORIAL/yamls/render_yaml.sh $TUTORIAL/yamls/hofx3d_aod.yaml > hofx3d_aod.yaml

# 3. Submit
qsub -A <project_code> -l "$PBS_SELECT" -l walltime=$PBS_WALLTIME \
     -v BUNDLE_DIR=$BUNDLE_DIR,EXE=mpasjedi_hofx3d.x,YAML=hofx3d_aod.yaml \
     $TUTORIAL/jobs/run_jedi.pbs
```

When the job ends, check the log `hofx3d_aod.log`: a successful run has a line that starts with
`Run: Finishing oops::HofX3D` and ends with `status = 0`.
Near the end of the log, JEDI prints a short summary for each observer (number of observations, mean H(x), …).

## 7. Look at the result

The output files in `hofx/` are IODA files with extra groups:

| Group | Meaning |
|---|---|
| `ObsValue` | the observation *y* (copied from the input) |
| `hofx` | the simulated observation H(x) |
| `EffectiveQC` | the QC result: **0 = passed**, any other number = rejected (the number says which filter rejected it) |
| `EffectiveError` | the observation error used |

A minimal Python check of O − B at 550 nm (OCI channel 4):

```python
import os, numpy as np, xarray as xr
f = xr.open_datatree(f"hofx/hofx_oci_uaa_aod_{os.environ['ANA_YMDH']}.h5")   # ANA_YMDH comes from case_settings.sh
y   = f['ObsValue']['aerosolOpticalDepth'].sel(Channel=4).values
hx  = f['hofx']['aerosolOpticalDepth'].sel(Channel=4).values
qc  = f['EffectiveQC']['aerosolOpticalDepth'].sel(Channel=4).values
ok  = qc == 0
omb = y[ok] - hx[ok]
print(f'{ok.sum()} obs passed QC;  mean O-B = {omb.mean():.3f};  RMS O-B = {np.sqrt((omb**2).mean()):.3f}')
```

A positive mean O − B means the model has **less** aerosol than observed.

## Exercises

1. Run H(x) once with `AerosolCoeff.nc4` and once with `AerosolCoeff.GOCART-GEOS5.nc4` (remember to add
   `Aerosol_Model: GOCART-GEOS5`). How does the mean O − B at 550 nm change? Which warnings disappear from the log?
2. Compare H(x) at 354 nm and 870 nm for OCI. Which wavelength has the larger AOD? Why?
3. Change `model units coeff` to `1.0` and rerun. What happens to H(x)? (This is a common mistake!)

:::{admonition} What you learned
:class: tip
* **H(x)** turns the model state into simulated observations; **O − B** tells you how far the model is from the data.
* For AOD, UFO uses **`AodCRTM`**: mass of each species × mass extinction coefficient from a **CRTM aerosol LUT**.
* `AerosolCoeff.nc4` is our **baseline LUT**. The LUT file name sets the aerosol model; GOCART-GEOS5 and NAAPS also
  need `Aerosol_Model` for the humidity dependence.
* **`AerosolOption`** must list species that exist in the model **and** are mapped in the LUT. With the baseline
  LUT, nitrate and brown carbon are ignored.
:::

**Next:** [Variational data assimilation](../da/variational.md), where we use O − B to *correct* the model.
