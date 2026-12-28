---
title: Using the existing mpas-bundle build
short_title: Use the existing build
---

To run the tutorial you don't need to compile anything: a build of **PACE-DAAQ/mpas-bundle** (JEDI plus
MPAS-GOCART2G) already exists on Derecho. You only need [your own build](derecho.md) if you want to change
JEDI or MPAS code.

[Running JEDI on Derecho](mpas_bundle.md) explains what a bundle is and lists its components.

| | |
|---|---|
| Build folder | `/glade/work/swei/mpas-gocart2g-jedi/mpas-bundle` |
| Source | PACE-DAAQ/mpas-bundle, default branch `mpas-gocart2g` (commit `d52f5ee`), the same code [Build your own](derecho.md) compiles |
| Compiler and libraries | GNU 12.4.0, spack-stack 1.9.3 (loaded by `env-setup/gnu-derecho.sh`) |
| Settings | `Release`, single precision (`MPAS_DOUBLE_PRECISION=OFF`), built without the test-data repositories (Step 3, option B of [Build your own](derecho.md#step-3)) |

This is the build the tutorial examples were tested with. Everyone on Derecho can read it.

To use it, point `BUNDLE_DIR` at it and check that the executables are there:

```bash
export BUNDLE_DIR=/glade/work/swei/mpas-gocart2g-jedi/mpas-bundle
ls $BUNDLE_DIR/build/bin/mpasjedi_hofx3d.x $BUNDLE_DIR/build/bin/mpasjedi_variational.x
```

Then set up your environment as described [below](#setup-environment).

:::{warning}
A shared build is **read-only for you**: never run `cmake` or `make` in it. Run the tutorial in your own run
folder (the case settings put it in your scratch space). The build belongs to one person and can be updated or
removed, so for longer projects [build your own copy](derecho.md).
:::

(setup-environment)=
## Set up your environment for the rest of the tutorial

```{include} ../_snippets/environment.md
```

:::{admonition} What you learned
:class: tip
* To only run the tutorial, use the existing build: set `BUNDLE_DIR` to it; don't run `cmake` or `make` in it.
* Every new terminal needs the environment set-up above (JEDI modules, converter Python packages, case settings).
* Always load `gnu-derecho.sh` with conda **deactivated**.
:::
