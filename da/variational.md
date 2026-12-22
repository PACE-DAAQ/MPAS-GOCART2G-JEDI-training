---
title: Variational data assimilation (3DVar and 3DEnVar)
short_title: 3DVar and 3DEnVar
---

```{include} ../_snippets/case_settings.md
```

In the previous section we computed H(x) and saw that the model and the observations disagree (O − B ≠ 0).
**Data assimilation (DA)** uses those differences to correct the model. The corrected state is called the
**analysis**, and it becomes the starting point of the next forecast.

## 1. The idea in one dimension

Suppose the model forecast (the **background**) says the AOD at a town is $x_b = 0.20$, and we trust it to about
$\sigma_b = 0.10$. A satellite observes $y = 0.40$, with an error of about $\sigma_o = 0.05$. What is our best estimate?

Common sense says: somewhere between 0.20 and 0.40, closer to the observation because it is more accurate.
The optimal answer weights each source by the **inverse of its error variance**:

$$
x_a = x_b + K\,(y - x_b), \qquad K = \frac{\sigma_b^2}{\sigma_b^2 + \sigma_o^2} = \frac{0.01}{0.01 + 0.0025} = 0.8,
$$

so $x_a = 0.20 + 0.8 \times 0.20 = 0.36$. The analysis moved 80 % of the way toward the observation.

* If the observation were **less** accurate than the model ($\sigma_o > \sigma_b$), $K$ would be small and the analysis would stay close to the background.
* $y - x_b$ is the O − B from the previous section; $x_a - x_b$ is called the **analysis increment**.

## 2. The same idea in many dimensions: the cost function

The real model state $\mathbf{x}$ has millions of numbers (20 aerosol species × 55 levels × 163,842 cells), and there
are thousands of observations $\mathbf{y}$. Variational DA finds the state that minimizes a **cost function**:

$$
J(\mathbf{x}) =
\underbrace{\tfrac{1}{2}(\mathbf{x}-\mathbf{x}_b)^\mathsf{T}\,\mathbf{B}^{-1}(\mathbf{x}-\mathbf{x}_b)}_{J_b:\ \text{stay close to the background}}
+
\underbrace{\tfrac{1}{2}\big(\mathbf{y}-H(\mathbf{x})\big)^\mathsf{T}\mathbf{R}^{-1}\big(\mathbf{y}-H(\mathbf{x})\big)}_{J_o:\ \text{stay close to the observations}}
$$

| Symbol | Name | In this tutorial |
|---|---|---|
| $\mathbf{x}_b$ | background | 6-hour MPAS-GOCART2G forecast |
| $\mathbf{y}$ | observations | PACE OCI AOD at 550 nm (IODA file) |
| $H$ | observation operator | `AodCRTM` (previous section) |
| $\mathbf{R}$ | observation-error covariance | diagonal; errors from the `ObsError` group |
| $\mathbf{B}$ | **background-error covariance** | **static** (3DVar) or **from an ensemble** (3DEnVar) |

$J_b$ and $J_o$ are exactly the 1-D formula above, written with matrices. The minimum of $J$ is the analysis $\mathbf{x}_a$.

### Why B matters so much

$\mathbf{B}$ describes how wrong we expect the background to be, and **how errors at different places and in different
variables are related**. It decides:

* **how much** the analysis changes (its diagonal: the background-error *variances*),
* **how far** one observation's information spreads in space (its *correlation length scales*), and
* **which variables** change: an AOD observation constrains only the *total* column; it is $\mathbf{B}$ that splits
  the increment between dust, sea salt, sulfate, … and between levels.

The two methods on this page differ **only** in how they build $\mathbf{B}$.

### How JEDI minimizes J

JEDI uses the **incremental** method. It searches for the increment $\delta\mathbf{x} = \mathbf{x} - \mathbf{x}_b$
with a linearized operator $\mathbf{H}$ (UFO provides its tangent-linear and adjoint, `AodCRTM` TL/AD):

* **Inner loop:** an iterative solver (here `DRPCG`, a preconditioned conjugate-gradient method) minimizes the
  quadratic cost for up to `ninner` iterations, or until the gradient has shrunk by `gradient norm reduction`.
* **Outer loop:** recomputes the full nonlinear H(x) at the new state and starts another inner loop. We use **one**
  outer loop; add more entries under `iterations:` to use more.

## 3. 3DVar: a static B

In **3DVar**, $\mathbf{B}$ is fixed ("static"): the same every day. It is built *offline* with the **BUMP** tool in
**SABER**, usually from statistics of many past forecasts, and factored as

$$
\mathbf{B} = \boldsymbol{\Sigma}\,\mathbf{C}\,\boldsymbol{\Sigma},
$$

| Factor | Meaning | YAML block |
|---|---|---|
| $\boldsymbol{\Sigma}$ | background-error **standard deviations** of each species at each grid point | `saber outer blocks` → `StdDev` (file `mpas.stddev.nc`) |
| $\mathbf{C}$ | **correlations**: smooth bell-shaped functions with given horizontal/vertical length scales | `saber central block` → `BUMP_NICAS` |

Our static $\mathbf{B}$ has **no correlation between species**: each species is corrected on its own,
with no link between, say, dust and sulfate. BUMP can store this in two ways, and the YAML must say
which one was used when the B files were built (`multivariate strategy`, set by the case settings):

| Strategy | What the B files contain | Used by |
|---|---|---|
| `univariate` | one correlation operator per species, each with its own length scales | 60 km case |
| `duplicated` | one correlation operator shared by all species | low-resolution case |

```yaml
background error:
  covariance model: SABER
  saber central block:
    saber block name: BUMP_NICAS
    active variables: *aerosols              # the 20 aerosol species
    read:
      io:
        data directory: <case data>/bump/static
        files prefix: mpas
      drivers:
        multivariate strategy: univariate    # or duplicated: must match how the B files were built
        read local nicas: true
      grids:
      - model:
          variables: *aerosols
  saber outer blocks:
  - saber block name: StdDev
    read:
      model file:
        filename: <case data>/bump/static/mpas.stddev.nc
        date: *analysisDate
        stream name: control
```

:::{warning}
Keep the `grids:` entry that lists the aerosol variables. Without it, NICAS is **not applied** to the aerosols: each
observation then changes only the single grid cell it falls in.
:::

**Pros:** cheap, needs no ensemble, smooth increments.
**Cons:** the same everywhere and every day: it doesn't know that today there is a smoke plume over Canada, so it
can't spread the increment along the plume.

## 4. 3DEnVar: a B from an ensemble

An **ensemble** is a set of $N$ forecasts that differ slightly (different initial conditions, emissions, …).
Where the members disagree, the forecast is uncertain. In **3DEnVar**, $\mathbf{B}$ is estimated from the
members:

$$
\mathbf{B}_e = \frac{1}{N-1}\,\mathbf{X}\mathbf{X}^\mathsf{T},
\qquad \mathbf{X} = [\,\mathbf{x}_1 - \bar{\mathbf{x}},\ \dots,\ \mathbf{x}_N - \bar{\mathbf{x}}\,].
$$

This $\mathbf{B}$ is **flow-dependent**: large where the members disagree (e.g. at the edge of a dust storm), and
shaped like today's weather. It is also **multivariate**: if dust and sea salt errors are related in the ensemble,
an AOD observation corrects both in a consistent way.

### Localization

With only $N = 60$ members, the ensemble also shows **spurious** correlations: random links between places thousands
of kilometres apart. **Localization** damps them by multiplying $\mathbf{B}_e$, element by element, with a function
$\mathbf{L}$ that goes from 1 near the observation to 0 far away:

$$
\mathbf{B} = \mathbf{L} \circ \mathbf{B}_e .
$$

In this tutorial $\mathbf{L}$ has a **1200 km** horizontal and **30 km** vertical length scale (files `bumploc_1200km30km_*`),
and the same localization is used for every species (`multivariate strategy: duplicated`), which keeps the
cross-species correlations.

```yaml
background error:
  covariance model: ensemble
  localization:
    localization method: SABER
    saber central block:
      saber block name: BUMP_NICAS
      active variables: *aerosols
      read:
        io:
          data directory: <case data>/bump/loc
          files prefix: bumploc_1200km30km
        drivers:
          multivariate strategy: duplicated
          read local nicas: true
  members from template:
    template:
      date: *analysisDate
      filename: <case data>/ens/mem%iMember%/mpasout.<date>.nc
      stream name: ensemble
      state variables: [ ...meteorology + 20 aerosol species... ]
    pattern: "%iMember%"
    start: 1
    zero padding: 3                # mem001, mem002, ...
    nmembers: 60
```

:::{important}
The members' `state variables` must contain the **full meteorology + aerosol** list, even though only the aerosols are
analysed (`analysis variables`). With aerosol-only members the run crashes while building the ensemble perturbations.
:::

**Pros:** flow-dependent, multivariate, no need to model $\mathbf{B}$ by hand.
**Cons:** needs an ensemble of forecasts (60 model runs every cycle!), and its quality depends on the ensemble size
and on the localization.

:::{admonition} Going further: hybrid
:class: seealso
Operational centres often combine both, $\mathbf{B} = \beta_s^2\mathbf{B}_\text{static} + \beta_e^2\,\mathbf{L}\circ\mathbf{B}_e$.
In JEDI this is `covariance model: hybrid` with a list of weighted `components`. PACE-DAAQ experiments use
20 % static + 80 % ensemble.
:::

## 5. The YAML files

Both configurations are in the `yamls/` folder of this repository. They are **identical except for the
`background error` block**:

| Section | Meaning |
|---|---|
| `cost function` → `cost type: 3D-Var` | 3DVar and 3DEnVar both use the "3D-Var" cost function; only B differs |
| `analysis variables` | what the analysis may change: the 20 aerosol species |
| `background` | the background file and the variables to read |
| `background error` | **B**: static (`3dvar_aod.yaml`) or ensemble (`3denvar_aod.yaml`) |
| `observations` | OCI 550 nm is **assimilated**; AERONET is `monitoring only: true`: H(x) is computed but the data do not affect the analysis, so AERONET is an independent check |
| `variational` | the minimizer and the inner/outer loops |
| `output` | where to write the analysis (`an/an.<date>.nc`) |

The OCI observer also has more **QC filters** than in the H(x) example:

* `Gaussian Thinning` keeps about one pixel per 30 km: neighbouring pixels have correlated errors, and $\mathbf{R}$
  assumes they don't.
* `Background Check` rejects observations with $|y - H(x_b)| > 5\,\sigma_o$: such large differences usually mean
  a bad retrieval (e.g. cloud contamination).

## 6. Run 3DVar and 3DEnVar

Set up your environment ([Step 6 of the build page](../setups/derecho.md#step-6-set-up-your-environment-for-the-rest-of-the-tutorial)), then:

```bash
TUTORIAL=<your copy of the tutorial repository>
source $TUTORIAL/setups/case_settings.sh

for method in 3dvar 3denvar; do
  mkdir -p $WORK_DIR/$method && cd $WORK_DIR/$method
  ln -sf $CASE_DATA/run_inputs/* .
  mkdir -p an diag
  bash $TUTORIAL/yamls/render_yaml.sh $TUTORIAL/yamls/${method}_aod.yaml > ${method}_aod.yaml
  qsub -A <project_code> -l "$PBS_SELECT" -l walltime=$PBS_WALLTIME \
       -v BUNDLE_DIR=$BUNDLE_DIR,EXE=mpasjedi_variational.x,YAML=${method}_aod.yaml \
       $TUTORIAL/jobs/run_jedi.pbs
done
```

## 7. Did it work?

### Read the log

Open `3dvar_aod.log` (or `3denvar_aod.log`) and look for these lines:

```text
CostJo   : Nonlinear Jo(oci_uaa_aod) = 39511.8, nobs = 47839, Jo/n = 0.825932, err = 0.145926
CostJo   : Nonlinear Jo(aeronet_aod) = 2.56999e+06, nobs = 42111, Jo/n = 61.0289, err = 0.02 (Monitoring only)
  Quadratic cost function: J   ( 0) = 39511.76888680848
  ...
  Norm reduction (32) = 0.0009545281395427085
  Quadratic cost function: J   (32) = 17016.42708993348
CostJo   : Nonlinear Jo(oci_uaa_aod) = 13938.3, nobs = 47839, Jo/n = 0.291359, err = 0.145926
Run: Finishing oops::Variational<MPAS, UFO and IODA observations> with status = 0
```

(These lines are from the 120 km case with 3DEnVar. Your numbers should be very close; with the 60 km case they differ.)

* `nobs`: how many observations were assimilated after QC.
* **$J$ decreases** during the inner loop, and `Norm reduction` falls below `gradient norm reduction` (1e-3).
  If it does not, the minimization stops after `ninner` iterations (60). The 120 km 3DVar run does this, but
  $J$ hardly changes over the last 30 iterations, so the result is fine.
* **AERONET's large `Jo/n` is not a problem.** AERONET is `monitoring only`: JEDI computes H(x), O − B and O − A
  for it but leaves it out of $J$ (the line ends with `(Monitoring only)`). Its `Jo/n` is large because the AERONET
  files give a very small error, 0.02. Use the AERONET O − B and O − A below as an independent check instead.
* **$J_o$ after** the minimization is smaller than before: the analysis is closer to the observations.
* **$J$ at the minimum divided by `nobs`** is a quick check of the error statistics: when $\mathbf{B}$ and $\mathbf{R}$
  are well tuned it is close to **0.5**. Much larger values suggest the errors are too small (or the data are biased);
  much smaller values suggest they are too large.

### Look at the observation-space diagnostics

The files in `diag/` have the same groups as the H(x) output, but with a number for each outer loop:

| Group | Meaning |
|---|---|
| `hofx0`, `ombg` | H(x) and O − B for the **background** |
| `hofx1`, `oman` | H(x) and O − A for the **analysis** |
| `EffectiveQC0`, `EffectiveQC1` | QC result at each outer loop (0 = used) |
| `EffectiveError0`, `EffectiveError1` | observation error used |

```python
import os, numpy as np, xarray as xr
f = xr.open_datatree(f"diag/diag_oci_uaa_aod_{os.environ['ANA_YMDH']}.h5")   # ANA_YMDH comes from case_settings.sh
ok   = f['EffectiveQC0']['aerosolOpticalDepth'].sel(Channel=4).values == 0
omb  = f['ombg']['aerosolOpticalDepth'].sel(Channel=4).values[ok]
oma  = f['oman']['aerosolOpticalDepth'].sel(Channel=4).values[ok]
print(f'RMS O-B = {np.sqrt(np.mean(omb**2)):.3f}   RMS O-A = {np.sqrt(np.mean(oma**2)):.3f}')
```

The analysis should fit the assimilated OCI data better (RMS O − A < RMS O − B). The real test is AERONET,
which was **not** assimilated: if the AERONET O − A is also smaller than its O − B, the analysis improved the aerosol
field, not only the fit to the satellite.

### Look at the increment

The increment $\mathbf{x}_a - \mathbf{x}_b$ shows what DA changed. For example, the increment of the smallest dust bin
on every level:

```bash
module load nco
ncdiff -v mass_fraction_of_dust001_in_air an/an.${ANA_FILEDATE}.nc \
       $CASE_DATA/bg/mpasout.${ANA_FILEDATE}.nc  increment_du001.nc
```

## Exercises

1. Compare the 3DVar and 3DEnVar increments of total dust and of sulfate. Which method spreads the increment further?
   Which one changes species that the observations can't tell apart?
2. In `3denvar_aod.yaml`, set `nmembers: 10`. How do the increments and $J_o$ after minimization change? Why?
3. Set `ninner: 10` instead of 60. Did the minimization converge? Compare RMS O − A.
4. Remove `monitoring only: true` from the AERONET observer so that AERONET is assimilated too. What can you no longer
   use AERONET for?

:::{admonition} What you learned
:class: tip
* Variational DA finds the state that best fits both the **background** (weighted by $\mathbf{B}^{-1}$) and the
  **observations** (weighted by $\mathbf{R}^{-1}$).
* **3DVar** uses a **static**, modelled $\mathbf{B} = \boldsymbol{\Sigma}\mathbf{C}\boldsymbol{\Sigma}$ (BUMP/NICAS).
* **3DEnVar** uses a **flow-dependent** $\mathbf{B}$ from an ensemble, with **localization** to remove spurious
  long-distance correlations.
* Check a run with $J$ and $J_o/n$ in the log, **O − B vs O − A** in the diagnostics, and independent
  (monitoring-only) observations such as AERONET.
:::
