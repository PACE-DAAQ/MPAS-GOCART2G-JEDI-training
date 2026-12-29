---
title: Building your own mpas-bundle
short_title: Build your own
---

:::{tip} Do you need your own build?
Only if you want to change JEDI or MPAS code. To run the tutorial, [use the existing build](existing_build.md)
instead and skip this page.
:::

On this page you will download and compile **[PACE-DAAQ/mpas-bundle](https://github.com/PACE-DAAQ/mpas-bundle)**
on NCAR's Derecho supercomputer. [Running JEDI on Derecho](mpas_bundle.md) lists what is inside it.

The steps below follow the bundle's own
[installation guide](https://github.com/PACE-DAAQ/mpas-bundle#installation), with the Derecho details filled
in. The guide still has text from the upstream JCSDA bundle; **where the two differ, follow this page**:

* clone `PACE-DAAQ/mpas-bundle`, not `JCSDA/mpas-bundle`;
* on the `mpas-gocart2g` branch MPAS is single precision by default (`MPAS_DOUBLE_PRECISION=OFF`), not double;
* compile in the `develop` queue with 48 GB of memory (Step 4), not `main` with the default memory.

:::{important} You need access to `PACE-DAAQ/gocartMPAS`
All the repositories the bundle downloads are public except **`PACE-DAAQ/gocartMPAS`** (MPAS-GOCART2G),
which is private. Before Step 3, ask a PACE-DAAQ organization owner on GitHub to give your GitHub account
read access to it. Without it, `cmake` stops with an authentication error when it tries to clone `MPAS`.
:::

:::{important}
Compiling takes about **10–15 minutes** on 32 cores (about 20 GB of memory). Have at least **30 GB** of free
disk space: about 26 GB after Step 3, mostly test data, plus about 2 GB for the compiled build. Build in your `/glade/work` space, not in your home directory, which is small.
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

(step-3)=
## Step 3. Configure with CMake (on a login node)

CMake reads the bundle's `CMakeLists.txt`, **downloads every component with `git clone`**, and
writes the Makefiles. Derecho compute nodes cannot reach the internet, so run this step on a **login node**.

```bash
mkdir -p /glade/work/$USER/mpas-bundle/build
cd /glade/work/$USER/mpas-bundle/build
```

Then run **one** of the two commands below. They differ only in where the unit-test data (for `ctest`) come from.

**Option A: with the test-data repositories (recommended)**

```bash
cmake ..
```

This also clones `ioda-data`, `ufo-data` and `mpas-jedi-data`, the test data that match the exact versions of
ioda, ufo and mpas-jedi the bundle pins. You need them to check your build with `ctest`, and to run the unit
tests if you change JEDI code later. The repositories sit in the `JCSDA-internal` GitHub organization but are
public, so you don't need extra access.

**Option B: without the test-data repositories**

```bash
cmake .. \
  -DENABLE_IODA_DATA=OFF      -DBUNDLE_SKIP_IODA-DATA=ON \
  -DENABLE_UFO_DATA=OFF       -DBUNDLE_SKIP_UFO-DATA=ON \
  -DENABLE_MPAS_JEDI_DATA=OFF -DBUNDLE_SKIP_MPAS-JEDI-DATA=ON
```

* `-DBUNDLE_SKIP_*-DATA=ON` tells the bundle not to clone the repository.
* `-DENABLE_*_DATA=OFF` tells ioda, ufo and mpas-jedi not to look for it. Instead, CMake downloads a
  **release tarball** of the test data into `mpas-bundle/test-data-release/`.
* Use both flags for each repository: `ENABLE_*_DATA=OFF` alone doesn't stop the clone.

The tarballs are older releases than the pinned repositories, so some ctests may fail with option B even
when the build is fine. The tutorial itself runs the same with either option.

**Both options** also download the CRTM coefficient tarball for the ufo tests (9.6 GB) into
`mpas-bundle/test-data-release/`. The tarball and its unpacked files take up about 21 GB together. In our test
on a Derecho login node, option A took **19 minutes** and used **26 GB** in total. Unpacking the CRTM files
(about 8 minutes) and cloning `ufo-data` (about 5 minutes) took the most time, so `cmake` can look stuck there;
let it run. Your time will depend on the network and file system.

Other settings you don't need to change:

* **Single precision.** On this branch MPAS is built in single precision by default
  (`MPAS_DOUBLE_PRECISION=OFF`), which is what the cycling experiments use.
* **GOCART2G.** `DO_GOCART2G=ON` is already the default, so MPAS is built with the GOCART2G aerosol scheme.

A successful configuration ends with lines like:

```text
-- Configuring done (1097.7s)
-- Generating done (20.1s)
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
`make` also builds the unit tests, which you can run with `ctest` from `build/mpas-jedi` on a compute node.
They are a good check of your build if you configured with option A. The mpas-jedi reference results are
made in double precision, so with this single-precision build some mpas-jedi tests can fail on small
differences; the bundle's guide builds with `-DMPAS_DOUBLE_PRECISION=ON` when the goal is the full test suite.
Running ctest is **not needed** for this tutorial.
:::

## Step 6. Set up your environment for the rest of the tutorial

```{include} ../_snippets/environment.md
```

:::{admonition} What you learned
:class: tip
* A **bundle** builds all the JEDI components (oops, ioda, ufo, crtm, saber, …) plus MPAS-GOCART2G together.
* Configure with `cmake` on a **login node** (it needs the internet); compile with `make` on a **compute node**.
* Configure with the test-data repositories (option A) so `ctest` can check your build; the tutorial itself doesn't need them.
* Always load `gnu-derecho.sh` with conda **deactivated**.
:::
