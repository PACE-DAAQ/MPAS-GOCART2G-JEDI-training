#!/bin/bash
# Stage the 120 km tutorial case from the scratch work area into TUTORIAL_DATA
# (layout: see the bottom of setups/case_settings.sh). Copies real files (no links),
# so the staged data do not depend on scratch or on other people's folders.
#
#   bash stage_120km.sh [TUTORIAL_DATA]
set -eu
DEST=${1:-/glade/work/swei/mpas-gocart2g-jedi/tutorial}
SRC=/glade/derecho/scratch/swei/tutorial_lowres
CRTM=/glade/campaign/ncar/nmmm0081/input/jedi/crtm_coeffs
OBS=/glade/campaign/ncar/nmmm0081/input/obs
DATE=2024-07-22_18.00.00; YMDH=2024072218
C=$DEST/120km
cp_l() { rsync -a --copy-links --chmod=D755,F644 "$@"; }   # follow links, readable by everyone

mkdir -p $DEST/crtm_coeffs $DEST/obs $C/run_inputs $C/bg $C/ens $C/bump/static $C/bump/loc
umask 022

echo "== crtm_coeffs (shared by all cases)"
cp_l $CRTM/ $DEST/crtm_coeffs/

echo "== obs (shared by all cases)"
cp_l $OBS/oci_uaa_pace_aod/$YMDH/oci_uaa_pace_aod_obs_$YMDH.h5 \
     $OBS/aeronet_l20_aod/$YMDH/aeronet_l20_aod_obs_$YMDH.h5 $DEST/obs/

echo "== 120km/run_inputs"
H=$SRC/hofx_test
cp_l $SRC/case120/namelist.atmosphere_120km $SRC/case120/streams.atmosphere_120km \
     $SRC/case120/x1.40962.invariant.nc $SRC/case120/templateFields.40962.nc \
     $H/x1.40962.graph.info.part.128 $H/stream_list.atmosphere.* \
     $H/geovars.yaml $H/keptvars.yaml $H/obsop_name_map.yaml \
     $H/*.TBL $H/*.DBL $H/RRTMG_* $H/CAM_* $H/CCN_ACTIVATE_DATA $H/VERSION $C/run_inputs/

echo "== 120km/bg"
cp_l $SRC/regrid/out/mpasout.$DATE.nc $C/bg/

echo "== 120km/ens (60 members)"
cp_l $SRC/regrid/ens/ $C/ens/ --exclude='remap.log'

echo "== 120km/bump/static"
cp_l $SRC/bump_static/nicas/ $C/bump/static/
cp_l $SRC/bump_static/mpas.stddev.nc $C/bump/static/

echo "== 120km/bump/loc"
cp_l $SRC/bump_loc/loc/ $C/bump/loc/

echo "== done"; du -sh $DEST/* $C/*
