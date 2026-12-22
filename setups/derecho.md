---
title: Building mpas-bundle on Derecho
short_title: Build on Derecho
---

In this section you will download and compile **PACE-DAAQ/mpas-bundle** on NCAR's Derecho supercomputer.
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

:::{important}
Compiling takes about **10–15 minutes** on 32 cores (about 20 GB of memory) and needs several GB of disk
space. Build in your `/glade/work` space, not in your home directory, which is small.
:::

## Shortcut: use an existing build

You only need your own build if you want to change JEDI or MPAS code. To run the tutorial, you can use a
build that already exists on Derecho and **skip Steps 0–5**:

| | |
|---|---|
| Build folder | `/glade/work/swei/mpas-gocart2g-jedi/mpas-bundle` |
| Source | PACE-DAAQ/mpas-bundle, default branch `mpas-gocart2g` (commit `d52f5ee`), the same code Steps 1–5 build |
| Compiler and libraries | GNU 12.4.0, spack-stack 1.9.3 (loaded by `env-setup/gnu-derecho.sh`) |
| Settings | `Release`, single precision (`MPAS_DOUBLE_PRECISION=OFF`), test-data repositories skipped |

This is the build the tutorial examples were tested with. Everyone on Derecho can read it.

To use it, point `BUNDLE_DIR` at it and check that the executables are there:

```bash
export BUNDLE_DIR=/glade/work/swei/mpas-gocart2g-jedi/mpas-bundle
ls $BUNDLE_DIR/build/bin/mpasjedi_hofx3d.x $BUNDLE_DIR/build/bin/mpasjedi_variational.x
```

Then go straight to [Step 6](#step6-environment).

:::{warning}
A shared build is **read-only for you**: never run `cmake` or `make` in it. Run the tutorial in your own run
folder (the case settings put it in your scratch space). The build belongs to one person and can be updated or
removed, so for longer projects build your own copy with the steps below.
:::

## Step 0. One-time Git setup

You need this only once per Derecho account.

```bash
git config --global user.name  "Your Name"
git config --global user.email "you@example.edu"
git config --global credential.helper 'cache --timeout=3600'   # remember your GitHub token for 1 h
git lfs install                                                # some repositories store large files with Git LFS
```

## Step 1. Clone the bundle

```bash
cd /glade/work/$USER
git clone https://github.com/PACE-DAAQ/mpas-bundle.git
cd mpas-bundle
git branch --show-current        # should print: mpas-gocart2g
```

## Step 2. Load the software environment

JEDI depends on many libraries (compilers, MPI, NetCDF, eckit, atlas, …). On Derecho they come from
**spack-stack**, and the bundle ships a script that loads all of them:

```bash
source /glade/work/$USER/mpas-bundle/env-setup/gnu-derecho.sh
```

:::{warning} Turn off conda first
If you use conda, run `conda deactivate` **until no environment is active** (your prompt no longer shows
`(base)` or any other name) *before* sourcing the script. The script deactivates only one level. If a
conda Python is still visible, CMake can pick it up and build the Python bindings (`pyioda`) for the
wrong Python version, and the IODA converters will then fail with `ImportError` or `undefined symbol`.
:::

We use the **GNU** compiler (`gnu-derecho.sh`), which is recommended for mpas-bundle. An Intel version
(`intel-derecho.sh`) also exists.

## Step 3. Configure with CMake (on a login node)

CMake reads the bundle's `CMakeLists.txt`, **downloads every component with `git clone`**, and
writes the Makefiles. Derecho compute nodes cannot reach the internet, so run this step on a **login node**.

```bash
mkdir -p /glade/work/$USER/mpas-bundle/build
cd /glade/work/$USER/mpas-bundle/build

cmake .. \
  -DENABLE_IODA_DATA=OFF      -DBUNDLE_SKIP_IODA-DATA=ON \
  -DENABLE_UFO_DATA=OFF       -DBUNDLE_SKIP_UFO-DATA=ON \
  -DENABLE_MPAS_JEDI_DATA=OFF -DBUNDLE_SKIP_MPAS-JEDI-DATA=ON
```

What these options mean:

* **`ioda-data`, `ufo-data` and `mpas-jedi-data`** hold the test data for the automatic unit tests (ctests).
  They live in a JCSDA-internal GitHub organization that most users cannot access, and **you do not need them
  for this tutorial**. `-DENABLE_*_DATA=OFF` says "do not use the test-data repositories", and
  `-DBUNDLE_SKIP_*-DATA=ON` tells the bundle not to try to clone them. Use both: in the current bundle,
  only the `BUNDLE_SKIP_*` flags actually stop the clone.
* **Single precision.** On this branch MPAS is built in single precision by default
  (`MPAS_DOUBLE_PRECISION=OFF`), which is what the cycling experiments use. You do not need to set it.
* **GOCART2G.** `DO_GOCART2G=ON` is already the default, so MPAS is built with the GOCART2G aerosol scheme.

A successful configuration ends with lines like:

```text
-- Configuring done
-- Generating done
-- Build files have been written to: /glade/work/<user>/mpas-bundle/build
```

:::{tip}
If `git clone` asks for a password for a GitHub repository, use a GitHub
[personal access token](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens)
instead of your password.
:::

## Step 4. Compile (on a compute node)

Compiling uses a lot of memory and CPU, which login nodes don't allow, so compile on a compute node.
You have two options; both use the **`develop` queue**, which is meant for short jobs like this and usually starts
quickly. Replace `<project_code>` with your Derecho project code.

A test build used 32 cores, about 20 GB of memory (we ask for 48 GB to be safe) and 10 minutes.

### Option A: batch job (recommended)

The bundle includes a helper that writes a PBS job script for you:

```bash
cd /glade/work/$USER/mpas-bundle/build
bash ../env-setup/run_make.bundle.sh -A <project_code> -c gnu -q develop -n   # -n: write make.pbs.sh, don't submit yet
```

Before submitting, make two small fixes to the generated `make.pbs.sh`:

```bash
# 1. start the job in the build folder (PBS otherwise starts in your home directory)
sed -i 's|^date$|date\ncd $PBS_O_WORKDIR|' make.pbs.sh
# 2. ask for 48 GB of memory instead of the default 32 GB
sed -i 's|mem=32GB|mem=48GB|' make.pbs.sh

grep -n 'select\|PBS -q\|PBS_O_WORKDIR' make.pbs.sh    # check: mem=48GB, -q develop, cd $PBS_O_WORKDIR
qsub make.pbs.sh
```

The build log is written to `make.pbs.sh.log` in the build folder.

Check the job with `qstat -u $USER`. It can take up to 30 seconds after `qsub` before the job shows up.

### Option B: interactive session

Load the environment and go to the build folder **before** asking for the session: `-V` copies your current
environment (the loaded modules) into the session, and `$PBS_O_WORKDIR` is the folder you ran `qsub` from.

```bash
source /glade/work/$USER/mpas-bundle/env-setup/gnu-derecho.sh
cd /glade/work/$USER/mpas-bundle/build
qsub -V -A <project_code> -N build-mpas-bundle -q develop -l walltime=01:00:00 -l select=1:ncpus=32:mem=48GB -I
# ... wait for the session to start, then:
cd $PBS_O_WORKDIR
make -j32 2>&1 | tee log.make
```

`tee` shows the compiler output on the screen and also saves it in `log.make`, so you can search it for
`error` if the build stops.

## Step 5. Check the build

When `make` finishes, the executables are in `build/bin`. Check that the ones used in this tutorial exist:

```bash
cd /glade/work/$USER/mpas-bundle/build
ls bin/mpasjedi_hofx3d.x bin/mpasjedi_variational.x bin/mpas_atmosphere
ls bin/*aod*2ioda.py bin/aeronet*2ioda.py
```

| Executable | Used for |
|---|---|
| `mpasjedi_hofx3d.x` | Computing H(x), the model-simulated observations |
| `mpasjedi_variational.x` | 3DVar and 3DEnVar |
| `mpas_atmosphere` | Running the MPAS-GOCART2G forecast model |
| `*2ioda.py` | IODA converters |

:::{note} About ctest
`make` also builds unit tests that you can run with `ctest`. Many of them need the test-data
repositories we skipped in Step 3, so they will fail or try to download data. Running ctest is **not
needed** for this tutorial.
:::

(step6-environment)=
## Step 6. Set up your environment for the rest of the tutorial

Every time you open a new terminal to run the tutorial, do the following:

```bash
# 0. Which build: your own (Steps 0-5) or the existing one (see "Shortcut" above)
export BUNDLE_DIR=/glade/work/$USER/mpas-bundle
# export BUNDLE_DIR=/glade/work/swei/mpas-gocart2g-jedi/mpas-bundle

# 1. Load the JEDI environment (conda deactivated first!)
source $BUNDLE_DIR/env-setup/gnu-derecho.sh
export LD_LIBRARY_PATH=$BUNDLE_DIR/build/lib:$LD_LIBRARY_PATH

# 2. Python packages and bindings needed by the IODA converters
module load py-netcdf4 py-h5py py-pandas py-scipy py-pyhdf
export PYTHONPATH=$BUNDLE_DIR/build/lib/python3.11:$PYTHONPATH

# 3. Tutorial case settings (paths, mesh, PBS resources)
cd <your copy of the tutorial repository>
export TUTORIAL_CASE=lowres       # or 60km
source setups/case_settings.sh
```

Two details matter here:

* **Add to `PYTHONPATH`, don't replace it** (keep the `:$PYTHONPATH` at the end). The `module load` line
  works by adding entries to `PYTHONPATH`; if you overwrite it, the converters fail with
  `ModuleNotFoundError: No module named 'netCDF4'`.
* The `python3.11` in the path must match the Python that spack-stack loads (`python3 --version` prints `3.11.x`).

:::{admonition} What you learned
:class: tip
* A **bundle** builds all the JEDI components (oops, ioda, ufo, crtm, saber, …) plus MPAS-GOCART2G together.
* To only run the tutorial, you can use an existing build: set `BUNDLE_DIR` to it and go to Step 6.
* Configure with `cmake` on a **login node** (it needs the internet); compile with `make` on a **compute node**.
* You can skip the test-data repositories: the tutorial doesn't need them.
* Always load `gnu-derecho.sh` with conda **deactivated**.
:::
