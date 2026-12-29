Every time you open a new terminal to run the tutorial, do the following:

```bash
# 0. Which build: the existing one, or your own (see "Build your own mpas-bundle")
export BUNDLE_DIR=/glade/work/swei/mpas-gocart2g-jedi/mpas-bundle     # existing build
# export BUNDLE_DIR=/glade/work/$USER/mpas-bundle                    # your own build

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
