#!/bin/bash
# ---------------------------------------------------------------------------
# Case settings for the MPAS-GOCART2G-JEDI tutorial.
#
# This is the ONLY file you need to edit to switch between the 60 km case and
# the (upcoming) low-resolution case. Every run script and YAML template in the
# tutorial reads the variables below.
#
# Usage:
#   export TUTORIAL_CASE=60km      # or: lowres (not available yet)
#   source setups/case_settings.sh
# ---------------------------------------------------------------------------

# Where you cloned and built PACE-DAAQ/mpas-bundle (see "Running JEDI on Derecho").
export BUNDLE_DIR=${BUNDLE_DIR:-/glade/work/$USER/mpas-bundle}
export BUILD_DIR=${BUILD_DIR:-$BUNDLE_DIR/build}

# Shared, read-only tutorial data (initial conditions, B, ensemble, IODA obs, CRTM tables).
# TODO(tutorial maintainers): final location under swei's /glade/work is still being staged.
export TUTORIAL_DATA=${TUTORIAL_DATA:-/glade/work/swei/MPAS-GOCART2G-JEDI-tutorial/data}

# Your own run directory (scratch is fast and has plenty of space).
export WORK_DIR=${WORK_DIR:-/glade/derecho/scratch/$USER/mpas-gocart2g-jedi-tutorial}

# Analysis time used throughout the tutorial.
export ANA_DATE=2024-08-13T00:00:00Z     # ISO 8601, used inside the JEDI YAML
export ANA_FILEDATE=2024-08-13_00.00.00  # MPAS file-name time stamp
export ANA_YMDH=2024081300               # IODA file-name time stamp
export WINDOW_BEGIN=2024-08-12T21:00:00Z # 6-hour window centred on ANA_DATE
export WINDOW_LENGTH=PT6H

export TUTORIAL_CASE=${TUTORIAL_CASE:-60km}

case "$TUTORIAL_CASE" in
  60km)
    export MESH_NAME=x1.163842       # MPAS quasi-uniform 60 km mesh
    export MESH_RES=60km
    export NCELLS=163842
    export NMEMBERS=60               # ensemble size used by 3DEnVar
    export LOC_PREFIX=bumploc_1200km30km   # localization: 1200 km horizontal, 30 km vertical
    # PBS resources for the variational and HofX jobs
    export PBS_SELECT="select=4:ncpus=64:mpiprocs=64:mem=235GB"
    export NPROC=256                 # must match a graph.info.part.<NPROC> file
    export PBS_WALLTIME=00:30:00
    ;;
  lowres)
    # ------------------------------------------------------------------
    # PLACEHOLDER: the low-resolution case is not available yet.
    # Fill in the values below when the data are staged, then rerun
    #   export TUTORIAL_CASE=lowres; source setups/case_settings.sh
    # ------------------------------------------------------------------
    export MESH_NAME=TBD             # e.g. x1.10242 (240 km) or x1.2562 (480 km)
    export MESH_RES=TBD
    export NCELLS=TBD
    export NMEMBERS=TBD
    export LOC_PREFIX=TBD
    export PBS_SELECT="select=1:ncpus=64:mpiprocs=64:mem=235GB"   # TBD
    export NPROC=64                  # TBD
    export PBS_WALLTIME=00:20:00     # TBD
    echo "WARNING: the low-resolution case is not available yet (values are TBD)." >&2
    ;;
  *)
    echo "ERROR: unknown TUTORIAL_CASE='$TUTORIAL_CASE' (use 60km or lowres)" >&2
    return 1 2>/dev/null || exit 1
    ;;
esac

# Paths derived from the case. Data are organized by mesh resolution so the two
# cases can live side by side under TUTORIAL_DATA.
export CASE_DATA=$TUTORIAL_DATA/$MESH_RES
export CRTM_COEFFS=$TUTORIAL_DATA/crtm_coeffs/
export OBS_DIR=$TUTORIAL_DATA/obs

# Expected layout of $TUTORIAL_DATA (for the people staging the data):
#
#   crtm_coeffs/                 CRTM coefficients: AerosolCoeff.*.nc4, v.<sensor>.SpcCoeff.nc, v.<sensor>.TauCoeff.nc
#   obs/                         IODA files: <product>_obs_<YYYYMMDDHH>.h5
#   <MESH_RES>/run_inputs/       namelist.atmosphere_<MESH_RES>, streams.atmosphere_<MESH_RES>,
#                                stream_list.atmosphere.*, <MESH_NAME>.graph.info.part.<NPROC>,
#                                invariant/static file, MPAS physics tables (*.TBL, *.DBL, RRTMG_*),
#                                geovars.yaml, keptvars.yaml, obsop_name_map.yaml
#   <MESH_RES>/bg/               background: mpasout.<ANA_FILEDATE>.nc
#   <MESH_RES>/ens/memNNN/       ensemble members: mpasout.<ANA_FILEDATE>.nc (NNN = 001..NMEMBERS)
#   <MESH_RES>/bump/static/      static B: NICAS files (prefix "mpas") and mpas.stddev.nc
#   <MESH_RES>/bump/loc/         ensemble localization: NICAS files (prefix $LOC_PREFIX)

echo "Tutorial case : $TUTORIAL_CASE ($MESH_NAME, $NCELLS cells)"
echo "Bundle build  : $BUILD_DIR"
echo "Tutorial data : $CASE_DATA"
echo "Run directory : $WORK_DIR"
