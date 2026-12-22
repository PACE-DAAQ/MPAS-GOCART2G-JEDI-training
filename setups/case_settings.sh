#!/bin/bash
# ---------------------------------------------------------------------------
# Case settings for the MPAS-GOCART2G-JEDI tutorial.
#
# This is the ONLY file you need to edit to switch between the 60 km case and
# the low-resolution (120 km) case. Every run script and YAML template in the
# tutorial reads the variables below.
#
# Usage:
#   export TUTORIAL_CASE=lowres    # or: 60km
#   source setups/case_settings.sh
# ---------------------------------------------------------------------------

# Where you cloned and built PACE-DAAQ/mpas-bundle (see "Running JEDI on Derecho").
export BUNDLE_DIR=${BUNDLE_DIR:-/glade/work/$USER/mpas-bundle}
export BUILD_DIR=${BUILD_DIR:-$BUNDLE_DIR/build}

# Shared, read-only tutorial data (initial conditions, B, ensemble, IODA obs, CRTM tables).
export TUTORIAL_DATA=${TUTORIAL_DATA:-/glade/work/swei/mpas-gocart2g-jedi/tutorial}

# Your own run directory (scratch is fast and has plenty of space).
export WORK_DIR=${WORK_DIR:-/glade/derecho/scratch/$USER/mpas-gocart2g-jedi-tutorial}

export TUTORIAL_CASE=${TUTORIAL_CASE:-lowres}

# Each case has its own analysis time (set in the case blocks below):
#   ANA_DATE      ISO 8601, used inside the JEDI YAML
#   ANA_FILEDATE  MPAS file-name time stamp
#   ANA_YMDH      IODA file-name time stamp
#   WINDOW_BEGIN  start of the 6-hour window centred on ANA_DATE
export WINDOW_LENGTH=PT6H

case "$TUTORIAL_CASE" in
  60km)
    export ANA_DATE=2024-08-13T00:00:00Z
    export ANA_FILEDATE=2024-08-13_00.00.00
    export ANA_YMDH=2024081300
    export WINDOW_BEGIN=2024-08-12T21:00:00Z
    export MESH_NAME=x1.163842       # MPAS quasi-uniform 60 km mesh
    export MESH_RES=60km
    export NCELLS=163842
    export NMEMBERS=60               # ensemble size used by 3DEnVar
    export LOC_PREFIX=bumploc_1200km30km   # localization: 1200 km horizontal, 30 km vertical
    export B_STRATEGY=univariate     # static B: one NICAS per species (how this B was built)
    # PBS resources for the variational and HofX jobs
    export PBS_SELECT="select=4:ncpus=64:mpiprocs=64:mem=235GB"
    export NPROC=256                 # must match a graph.info.part.<NPROC> file
    export PBS_WALLTIME=00:30:00
    ;;
  lowres)
    # 120 km case made from the 60 km r6_oci experiment (Canadian wildfire smoke);
    # how it was made: data_prep/lowres_120km/README.md
    export ANA_DATE=2024-07-22T18:00:00Z
    export ANA_FILEDATE=2024-07-22_18.00.00
    export ANA_YMDH=2024072218
    export WINDOW_BEGIN=2024-07-22T15:00:00Z
    export MESH_NAME=x1.40962        # MPAS quasi-uniform 120 km mesh
    export MESH_RES=120km
    export NCELLS=40962
    export NMEMBERS=60               # ensemble size used by 3DEnVar
    export LOC_PREFIX=bumploc_600km30km    # localization: 600 km horizontal, 30 km vertical
    export B_STRATEGY=duplicated     # static B: one NICAS shared by all species (how the 120 km B was built)
    # PBS resources for the variational and HofX jobs (the B and localization files are for 128 tasks)
    export PBS_SELECT="select=1:ncpus=128:mpiprocs=128:mem=235GB"
    export NPROC=128                 # must match a graph.info.part.<NPROC> file
    export PBS_WALLTIME=00:15:00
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
#                                invariant/static file (with the GOCART2G fields) and template file named as in
#                                the streams file (120 km: x1.40962.invariant.nc, templateFields.40962.nc),
#                                MPAS physics tables (*.TBL, *.DBL, RRTMG_*),
#                                geovars.yaml, keptvars.yaml, obsop_name_map.yaml
#   <MESH_RES>/bg/               background: mpasout.<ANA_FILEDATE>.nc
#   <MESH_RES>/ens/memNNN/       ensemble members: mpasout.<ANA_FILEDATE>.nc (NNN = 001..NMEMBERS)
#   <MESH_RES>/bump/static/      static B: NICAS files (prefix "mpas") and mpas.stddev.nc
#   <MESH_RES>/bump/loc/         ensemble localization: NICAS files (prefix $LOC_PREFIX)

echo "Tutorial case : $TUTORIAL_CASE ($MESH_NAME, $NCELLS cells, analysis $ANA_DATE)"
echo "Bundle build  : $BUILD_DIR"
echo "Tutorial data : $CASE_DATA"
echo "Run directory : $WORK_DIR"
